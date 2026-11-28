"""Run a model or scripted control against the normal Windows game client."""

import argparse
from collections import Counter, deque
from concurrent.futures import ThreadPoolExecutor
import hashlib
import io
import json
import math
from pathlib import Path
import os
import re
import shutil
import subprocess
import sys
import time
from uuid import uuid4

from ai_actions import LANDMARKS, Skill, ThreatReflex, public_screen, validate
from ai_provider import ChatModel
from ai_win32 import FocusLost, GameWindow


SOURCES = {"vision": "vision_ai", "state": "state_ai", "script": "scripted_ai"}
KEY_HELP = (
    "Controls: W/A/S/D camera-relative move, left/right arrows orbit, J staff, Space evade, "
    "E interact/bond, R mount, F partner art, Q swap, T feed/heal, F5 save, Escape pause. "
    "For a fox: get close, weaken with J, sidestep the attack, press E when offered. "
    "Warm fires resupply and save. The Guixu fire finishes the chapter after the boss falls."
)


def game_prompt(source):
    if source == "state_ai":
        return (
            'Pick a listed choice index for a third-person game. Return one JSON object '
            'only: {"choice":0,"reason":"short explanation"}. The index must exist in '
            "choices. Use the objective, HUD and prior results. Read a visible trace, "
            "bond a weakened beast, feed/mount as needed and use fires as checkpoints. "
            "Retry a defeat. Do not stop until the actual requested goal is shown. "
            "When blocked or failing to progress, change the route or tactic."
        )
    base = (
        "You play Shanhai Qingqiu, a third-person adventure. Choose the next bounded game action. "
        'Return one JSON object, e.g. {"action":"press","target":"e","seconds":1,"reason":"collect the trace"}. '
        "Use English action identifiers. Keep reason short. Observe actual outcomes before deciding. "
        "Legal actions: move (north/south/west/east/nw/ne/sw/se, relative to camera), "
        "look (left/right), press (a key from controls), click (normalized numeric x and y), wait, stop. "
        "Seconds must be 0.18 to 7. " + KEY_HELP
    )
    return base + "Only the supplied game screenshot and previous actions are available. Read buttons and HUD visually."


def read_json(path):
    try:
        return json.loads(path.read_text(encoding="utf-8-sig"))
    except (OSError, ValueError):
        return None


def resize_frame(frame, width):
    from PIL import Image

    image = Image.open(io.BytesIO(frame)).convert("RGB")
    if image.width <= width:
        return frame
    image.thumbnail((width, round(width * 9 / 16)))
    resized = io.BytesIO()
    image.save(resized, format="JPEG", quality=76)
    return resized.getvalue()


def atomic_json(path, value):
    temporary = path.with_suffix(".tmp")
    temporary.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temporary.replace(path)


def visible_digest(observation):
    screen = public_screen(observation)
    hud = screen.get("hud", {})
    if not screen:
        return {}
    return {
        "page": screen.get("page"), "region": hud.get("region"), "objective": hud.get("objective"),
        "target": hud.get("target"), "hint": hud.get("hint"), "notice": hud.get("notice"),
        "party": hud.get("party"), "hp": hud.get("hp"), "status": hud.get("status"),
        "position_xz": screen.get("self_motion", {}).get("position_xz"),
    }


class Observation:
    def __init__(self, data_root, run, source):
        self.data_root = data_root
        self.run = run
        self.source = source
        self.path = None
        self.value = None
        self.updates = 0
        self.last_update = time.monotonic()
        self.next_read = 0.0

    def poll(self):
        now = time.monotonic()
        if now < self.next_read:
            return self.value
        self.next_read = now + 0.09
        candidates = [self.path] if self.path else self.data_root.glob("Godot/app_userdata/*/playtest/*/observation.json")
        for path in candidates:
            payload = read_json(path)
            if not payload or payload.get("schema") != 1 or payload.get("run") != self.run or payload.get("source") != self.source:
                continue
            if self.value is None or payload["ms"] > self.value["ms"]:
                self.last_update = now
                self.value = payload
                self.updates += 1
                self.path = path
            break
        return self.value


class GameEventInput:
    """Explicit laboratory adapter for a desktop without foreground access."""

    def __init__(self, process, observer):
        self.process = process
        self.observer = observer
        self.native = GameWindow(process.pid)
        self.held = set()
        self.sequence = 0

    def activate(self):
        return self.observer.path is not None and self.observer.updates >= 2

    def require_focus(self):
        if self.process.poll() is not None:
            raise FocusLost("The test game has exited")

    def viewport(self):
        if self.native.find():
            return self.native.viewport()
        return 0, 0, 1152, 648

    def request_close(self):
        if self.observer.path is not None and self.process.poll() is None:
            try:
                self.request("close")
                return True
            except FocusLost:
                pass
        return bool(self.native.find() and self.native.request_close())

    def request(self, op, **payload):
        self.require_focus()
        self.sequence += 1
        directory = self.observer.path.parent
        atomic_json(directory / "ai_command.json", {"run": self.observer.run,
                    "seq": self.sequence, "op": op, **payload})
        response_path = directory / f"ai_ack_{self.sequence}.json"
        deadline = time.monotonic() + (12.0 if op == "frame" else 8.0)
        while time.monotonic() < deadline:
            self.require_focus()
            ack = read_json(response_path)
            if ack and ack.get("seq") == self.sequence and ack.get("run") == self.observer.run:
                response_path.unlink(missing_ok=True)
                if ack.get("status") != "ok":
                    raise FocusLost(f"Game input rejected: {ack.get('status')}")
                return
            time.sleep(0.018)
        raise FocusLost(f"Game input timed out ({op})")

    def set_keys(self, keys):
        self.request("keys", keys=sorted(keys))
        self.held = set(keys)

    def tap(self, key):
        self.request("tap", key=key)

    def click(self, x, y):
        self.request("click", x=x, y=y)

    def frame(self):
        self.request("frame")
        return self.observer.path.with_name("ai_frame.jpg").read_bytes()

    def release(self):
        if self.held:
            self.held.clear()
            if self.process.poll() is None:
                try:
                    self.request("keys", keys=[])
                except FocusLost:
                    pass


class DriverLog:
    def __init__(self, observer, out):
        self.observer = observer
        self.out = out
        self.started = time.monotonic()
        self.path = out / "ai_decisions.jsonl"
        self.active_decision = None
        self.counts = Counter()

    def into_session(self):
        self.path = self.observer.path.with_name("ai_decisions.jsonl")

    def emit(self, event, **data):
        now = time.monotonic()
        observation = self.observer.value or {}
        estimated_ms = observation.get("ms", 0) + round((now - self.observer.last_update) * 1000)
        self.counts[event] += 1
        row = {
            "schema": 1, "run": self.observer.run, "source": self.observer.source,
            "session": observation.get("session"), "build": observation.get("build"),
            "event": event, "ms": estimated_ms, "anchor_ms": observation.get("ms"),
            "game_seq_at_anchor": observation.get("seq"), "runner_ms": round((now - self.started) * 1000),
            "decision_id": self.active_decision, "data": data,
        }
        with self.path.open("a", encoding="utf-8", newline="\n") as stream:
            stream.write(json.dumps(row, ensure_ascii=False, separators=(",", ":")) + "\n")


class RecordedInput:
    def __init__(self, device, record):
        self.device = device
        self.record = record

    def set_keys(self, keys):
        keys = set(keys)
        if keys != self.device.held:
            self.device.set_keys(keys)
            self.record.emit("input_hold", keys=sorted(keys))

    def tap(self, key):
        self.device.tap(key)
        self.record.emit("input_tap", key=key)

    def click(self, x, y):
        self.device.click(x, y)
        self.record.emit("input_click", x=round(x, 3), y=round(y, 3))

    def release(self):
        if self.device.held:
            self.device.release()
            self.record.emit("input_hold", keys=[])


def script_probe(observation, history):
    screen = public_screen(observation)
    page = screen.get("page")
    hud = screen.get("hud", {})
    action = {"action": "wait", "seconds": 0.35, "reason": "preview next visible state"}
    if page == "title":
        options = {row["action"] for row in screen.get("buttons", [])}
        action = {"action": "menu", "target": "continue" if "continue" in options else "new", "reason": "open journey"}
    elif page == "confirm":
        action = {"action": "menu", "target": "restart", "reason": "confirm new game"}
    elif page == "failure":
        action = {"action": "menu", "target": "retry", "reason": "retry the failed attempt"}
    elif page == "playing":
        recent = {r.get("reason") for r in history}
        motion = screen.get("self_motion", {})
        if hud.get("hint", "").startswith("E ") and "兽迹" in hud["hint"] and "inspect trace" not in recent:
            action = {"action": "interact", "reason": "inspect trace"}
        elif hud.get("notice", "").startswith("旅程已保存") or "write checkpoint" in recent:
            action = {"action": "stop", "reason": "scripted input probe finished"}
        elif "结契成功" in hud.get("notice", "") or "Lv." in hud.get("party", ""):
            if "羁绊 1" in hud.get("party", "") and "feed once" not in recent:
                action = {"action": "press", "target": "t", "reason": "feed once"}
            elif not motion.get("mounted") and "R  上鞍" in hud.get("status", ""):
                action = {"action": "mount", "reason": "board the fox"}
            elif "上鞍中" not in hud.get("status", ""):
                action = {"action": "press", "target": "f5", "reason": "write checkpoint"}
        elif hud.get("target") == "烛尾狐":
            action = {"action": "bond", "seconds": 6, "reason": "exercise capture by ordinary inputs"}
        else:
            action = {"action": "goto", "target": "fox_glade", "seconds": 5, "reason": "walk toward first fox"}
    return {"decision": action, "latency_ms": 0, "usage": {}}


def choices_for(observation):
    screen = public_screen(observation)
    if screen.get("page") != "playing":
        return [dict(action="menu", target=b["action"], label=b["label"], seconds=1)
                for b in screen.get("buttons", []) if b["action"] in
                {"new", "continue", "practice", "restart", "retry", "resume", "title", "quit", "save", "back"}]
    hud = screen.get("hud", {})
    notice = hud.get("hint", "")
    options = []

    def add(action, target, label, seconds=2):
        options.append(dict(action=action, target=target, label=label, seconds=seconds))

    if re.match(r"^(E\s|已燃\s+·\s+E\s)", notice):
        add("interact", "", "Use E on visible prompt: " + notice)
    if "结契" in notice or hud.get("target") in {"烛尾狐", "听岚鹿"}:
        add("bond", "", "Approach visible beast, weaken with staff, bond during recovery", 6)
    if re.search(r"R\s+上鞍", hud.get("status", "")):
        add("mount", "", "Mount the active beast")
    if re.search(r"R\s+下鞍", hud.get("status", "")):
        add("press", "r", "Dismount the active beast")
    if "Lv." in hud.get("party", ""):
        add("press", "t", "Feed the beast, heal and grow bond")
        add("press", "f5", "Save progress")
    if hud.get("target") == "裂碑狰":
        add("fight", "counter", "Counter the guardian when the visible attack opens", 6)
        add("fight", "partner", "Coordinate staff attacks and companion art", 6)
        add("fight", "pressure", "Press the guardian with staff and evasion", 6)
    add("waypoint", "", "Follow the HUD compass and current objective", 4)
    region = hud.get("region")
    groups = {
        "驿火渡": ("crossing", "first_trace", "fox_glade", "fork"),
        "赤叶坡": ("fork", "old_trail", "ember_entry", "ember_pass", "old_crossing", "camp_path", "camp_front"),
        "听岚台": ("camp_front", "ridge", "wind_pass", "gate_approach"),
        "归墟门": ("gate_approach", "arena", "guixu_fire", "ridge"),
    }
    for name in groups.get(region, ("first_trace", "fox_glade", "fork")):
        add("goto", name, "Travel to " + name, 6)
    add("look", "right", "Scan the area to the right", 0.8)
    add("wait", "", "Wait for the visible animation to finish", 0.8)
    add("stop", "", "Stop only if the requested playtest goal is achieved")
    return options


def verify_result(before, after, result):
    changed = [name for name, value in after.items() if before.get(name) != value]
    if after.get("page") == "failure":
        return "player_defeated", changed
    if after.get("page") == "complete":
        return "chapter_complete", changed
    if before.get("position_xz") and after.get("position_xz") and not changed and result == "skill_time_limit":
        return "no_visible_change", changed
    return result, changed


def play(args, observer, driver, record, model):
    source = observer.source
    prompt = game_prompt(source)
    history = deque(maxlen=5)
    skill = None
    future = None
    verifying = None
    next_call = 0.0
    calls = 0
    accepted = 0
    usage = Counter()
    errors = Counter()
    reflex = ThreatReflex()
    expired = time.monotonic() + args.seconds
    executor = ThreadPoolExecutor(max_workers=1, thread_name_prefix="strategy")
    outcome = "wall_budget"
    try:
        while time.monotonic() < expired:
            now = time.monotonic()
            obs = observer.poll() or {}
            if now - observer.last_update > 12.0:
                raise FocusLost("No recent observation from the launched game")
            driver.device.require_focus()
            visible = visible_digest(obs)
            if public_screen(obs).get("page") == "complete":
                outcome = "chapter_complete"
                break
            if verifying and now >= verifying[0]:
                _, before, result, decision = verifying
                checked, changed = verify_result(before, visible, result)
                record.emit("skill_result", result=checked, before=before, after=visible, changed=changed)
                history.append({"action": decision["action"], "target": decision["target"],
                                "reason": decision["reason"], "result": checked})
                verifying = None
            if future and future.done() and not verifying:
                response = future.result()
                usage.update(response.get("usage", {}))
                plan = None
                try:
                    if not response.get("error"):
                        decision = response.get("decision")
                        if isinstance(decision, dict) and "choice" in decision and source == "state_ai":
                            choice = decision["choice"]
                            if isinstance(choice, str) and re.fullmatch(r"[0-9]{1,3}", choice):
                                choice = int(choice)
                            if type(choice) is not int or not 0 <= choice < len(future_choices):
                                raise ValueError("choice index is not in the offered list")
                            decision = {**future_choices[choice], "reason": decision.get("reason", "")}
                        plan = validate(decision, source)
                except ValueError as error:
                    response["error"] = str(error)
                if future_page and future_page != visible.get("page"):
                    response["error"] = "page_changed_while_waiting"
                    plan = None
                elif (visible.get("hp") is not None and future_hp is not None
                      and visible["hp"] < future_hp - 20 and plan and plan["action"] in {"fight", "bond", "goto"}):
                    response["error"] = "combat_changed_while_waiting"
                    plan = None
                future = None
                previous_decision = record.active_decision
                record.active_decision = calls
                record.emit("strategy_reply", accepted=plan is not None, plan=plan, **response)
                if plan is None:
                    errors[response.get("error") or "missing_decision"] += 1
                    history.append({"result": response.get("error") or "missing_decision",
                                    "hint": "Choose an offered index or a legal action"})
                    next_call = now + max(args.cadence, 1.0)
                else:
                    accepted += 1
                    record.active_decision = previous_decision
                    driver.release()
                    reflex.reset()
                    if skill:
                        record.emit("skill_superseded", previous=skill.plan)
                    record.active_decision = calls
                    skill = Skill(plan)
                    before_skill = visible
                    record.emit("skill_start", plan=plan, visible=visible)
            if skill:
                result = skill.tick(driver, obs)
                if result:
                    driver.release()
                    if result == "requested_stop":
                        outcome = "requested_stop"
                        record.emit("skill_result", result=result, after=visible)
                        break
                    settle = 1.15 if skill.plan["action"] == "menu" else 0.30
                    verifying = (time.monotonic() + settle, before_skill, result, skill.plan)
                    skill = None
            if skill is None and source == "state_ai" and not args.no_reflex:
                if future is not None:
                    reflex.tick(driver, obs, record.emit)
                elif reflex.cue:
                    driver.release()
                    reflex.reset()
            prefetch = skill and skill.plan["action"] in {"wait", "goto", "waypoint", "fight", "bond"} and now >= skill.until - 1.0
            if future is None and not verifying and (skill is None or prefetch) and now >= next_call:
                if calls >= args.decisions:
                    if skill is None:
                        outcome = "decision_budget"
                        break
                else:
                    frame = driver.device.frame() if source == "vision_ai" or args.save_frames else None
                    if source == "vision_ai":
                        frame = resize_frame(frame, args.vision_width)
                    calls += 1
                    future_page = visible.get("page")
                    future_hp = visible.get("hp")
                    context = {"goal": args.goal, "history": list(history)}
                    if source != "vision_ai":
                        screen = public_screen(obs)
                        future_choices = choices_for(obs)
                        context.update(page=screen.get("page"), hud=screen.get("hud", {}), choices=[
                            f"{index}: {item['label']}" for index, item in enumerate(future_choices)])
                    if args.save_frames and frame:
                        (record.out / "frames" / f"{calls:04}.jpg").write_bytes(frame)
                    record.emit("strategy_request", request_id=calls, visible=visible,
                                offered=context.get("choices", []),
                                frame_sha256=hashlib.sha256(frame).hexdigest() if frame else None,
                                frame_saved=bool(frame and args.save_frames), goal=args.goal)
                    if source == "scripted_ai":
                        future = executor.submit(script_probe, obs, tuple(history))
                    else:
                        future = executor.submit(model.decide, prompt, context, frame if source == "vision_ai" else None)
                    next_call = now + args.cadence
            time.sleep(0.05)
    except FocusLost as error:
        outcome = "input_or_focus_lost"
        record.emit("runner_error", message=str(error))
    finally:
        driver.release()
        if future is not None:
            record.emit("strategy_cancelled", request_id=calls, cancelled_before_request=future.cancel())
        executor.shutdown(wait=True, cancel_futures=True)
        if future and not future.cancelled() and future.exception() is None:
            response = future.result()
            usage.update(response.get("usage", {}))
            record.emit("strategy_late_reply", request_id=calls, usage=response.get("usage", {}),
                        latency_ms=response.get("latency_ms"), error=response.get("error"))
    return {"outcome": outcome, "decisions_requested": calls, "decisions_accepted": accepted,
            "errors": dict(errors), "usage": dict(usage)}


def close_game(process, device):
    if process.poll() is not None:
        return
    if device.request_close():
        try:
            process.wait(timeout=8)
            return
        except subprocess.TimeoutExpired:
            pass
    process.terminate()
    process.wait(timeout=5)


def run(args):
    exe = args.game.resolve(strict=True)
    source = SOURCES[args.mode]
    model = None if source == "scripted_ai" else ChatModel(
        args.base_url, args.model, args.api_key_env, args.timeout, args.max_tokens,
        args.json_mode, args.thinking_off)
    run_id = uuid4().hex
    out = args.output.resolve() / run_id
    data_root = out / "profile"
    data_root.mkdir(parents=True)
    if args.save_frames:
        (out / "frames").mkdir()
    seed_sha = None
    if args.seed_save:
        # Exact archival copy into a disposable profile, with no data edits.
        seed = args.seed_save.resolve(strict=True)
        seed_sha = hashlib.sha256(seed.read_bytes()).hexdigest()
        save = data_root / "Godot" / "app_userdata" / "山海驭兽录" / "journey-valley-slice.json"
        save.parent.mkdir(parents=True)
        shutil.copyfile(seed, save)
    env = dict(os.environ, APPDATA=str(data_root), LOCALAPPDATA=str(data_root))
    if args.api_key_env:
        env.pop(args.api_key_env, None)
    headless = args.driver == "game_events" and source != "vision_ai" and not args.save_frames
    command = [str(exe), "--disable-vsync", "--log-file", str(out / "game.log")]
    if headless:
        command.append("--headless")
    else:
        command.extend(["--resolution", "1152x648", "--windowed"])
    command.extend(["--", f"--ai-player={source}", f"--ai-run={run_id}", f"--ai-transport={args.driver}"])
    observer = Observation(data_root, run_id, source)
    record = DriverLog(observer, out)
    process = subprocess.Popen(command, cwd=exe.parent, env=env,
                               creationflags=subprocess.CREATE_NO_WINDOW if headless else 0)
    device = GameEventInput(process, observer) if args.driver == "game_events" else GameWindow(process.pid)
    driver = RecordedInput(device, record)
    result = {"outcome": "startup_incomplete", "usage": {}}
    try:
        deadline = time.monotonic() + 30
        while time.monotonic() < deadline:
            if process.poll() is not None:
                raise FocusLost(f"Game quit at startup ({process.returncode})")
            if observer.poll() and device.activate():
                break
            time.sleep(0.20)
        else:
            raise FocusLost("Game observation or foreground window was unavailable")
        record.into_session()
        left, top, right, bottom = device.viewport()
        record.emit("driver_start", goal=args.goal, model=args.model if model else None, seed_sha256=seed_sha,
                    transport=args.driver, window_size=[right-left, bottom-top],
                    cadence_s=args.cadence, max_decisions=args.decisions)
        result = play(args, observer, driver, record, model)
    except (FocusLost, KeyboardInterrupt) as error:
        record.emit("runner_error", message=str(error) or "user_interrupt")
        result["outcome"] = "startup_or_input_interrupted"
    finally:
        driver.release()
        close_game(process, device)
    session_dir = observer.path.parent if observer.path else out
    game_summary = read_json(session_dir / "summary.json") or {}
    if any(attempt.get("outcome") == "complete" for attempt in game_summary.get("attempts", [])):
        result["outcome"] = "chapter_complete"
    result.update(run=run_id, session=game_summary.get("session"), source=source, transport=args.driver,
                  build=game_summary.get("build"), model=args.model if model else None,
                  seed_sha256=seed_sha, game_clean_exit=game_summary.get("clean_exit"),
                  game_counts=game_summary.get("counts", {}), driver_counts=dict(record.counts),
                  game_attempts=game_summary.get("attempts", []), elapsed_s=round(time.monotonic() - record.started, 2))
    tokens = result["usage"]
    if args.input_price is not None and args.output_price is not None and {"prompt_tokens", "completion_tokens"} <= tokens.keys():
        result["estimated_cost"] = round((tokens["prompt_tokens"] * args.input_price
                                          + tokens["completion_tokens"] * args.output_price) / 1e6, 8)
    record.emit("driver_end", outcome=result["outcome"])
    result["driver_counts"] = dict(record.counts)
    atomic_json(session_dir / "ai_summary.json", result)
    atomic_json(out / "run.json", {**result, "session_directory": str(session_dir)})
    print(out)
    print(json.dumps(result, ensure_ascii=False))
    if result["outcome"] in {"startup_or_input_interrupted", "input_or_focus_lost"}:
        return 1
    return 3 if args.require_complete and result["outcome"] != "chapter_complete" else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", required=True, type=Path)
    parser.add_argument("--mode", choices=SOURCES, default="state")
    parser.add_argument("--driver", choices=("desktop", "game_events"), default="desktop")
    parser.add_argument("--base-url", default="http://127.0.0.1:11434/v1")
    parser.add_argument("--model")
    parser.add_argument("--api-key-env")
    parser.add_argument("--goal", default="Complete the chapter using ordinary inputs. Explore, bond the fox, feed, ride, resupply and defeat the guardian. Retry if needed.")
    parser.add_argument("--seed-save", type=Path, help="Exact test archive; omitting it starts a clean profile")
    parser.add_argument("--output", type=Path, default=Path("build/AI-Player/runs"))
    parser.add_argument("--seconds", type=float, default=360)
    parser.add_argument("--decisions", type=int, default=80)
    parser.add_argument("--cadence", type=float, default=2.3)
    parser.add_argument("--timeout", type=float, default=30)
    parser.add_argument("--max-tokens", type=int, default=220)
    parser.add_argument("--json-mode", action="store_true")
    parser.add_argument("--thinking-off", action="store_true")
    parser.add_argument("--save-frames", action="store_true")
    parser.add_argument("--no-reflex", action="store_true", help="Disable state-mode defense while waiting for the model")
    parser.add_argument("--vision-width", type=int, default=640, choices=range(320, 961),
                        metavar="320..960", help="Maximum image width sent to the vision model")
    parser.add_argument("--require-complete", action="store_true", help="Return nonzero if the chapter was not completed")
    parser.add_argument("--input-price", type=float, help="Currency units per million prompt tokens")
    parser.add_argument("--output-price", type=float, help="Currency units per million completion tokens")
    args = parser.parse_args()
    if args.mode != "script" and not args.model:
        parser.error("--model is required when using an LLM")
    if (not all(math.isfinite(x) for x in (args.seconds, args.cadence, args.timeout))
            or args.seconds < 1 or args.decisions < 1 or args.cadence < 0.60 or args.timeout < 1 or args.max_tokens < 32):
        parser.error("Invalid time, cadence, decision or output-token budget")
    try:
        return run(args)
    except (OSError, ValueError) as error:
        print(error, file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
