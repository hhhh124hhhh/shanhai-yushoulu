"""Bounded player-facing skills. No access to game memory, saves or result events."""

import math
import re
import time

from ai_win32 import KEYS


# Named waypoints on a tester's route card. The controller still uses ordinary
# movement and can be blocked by terrain, collisions and mount requirements.
LANDMARKS = {
    "first_trace": (-3.1, 9, 2.0), "fox_glade": (-2, 3, 2.2),
    "crossing": (0, 22.2, 1.0), "fork": (-6, -18, 2.3),
    "old_trail": (-2, -35.0, 1.6), "old_crossing": (10.8, -33, 1.8),
    "ember_entry": (-20, -25.7, 0.9), "ember_pass": (-20, -36.7, 1.0),
    "camp_path": (14, -46, 2.0),
    "camp_front": (29, -49.7, 0.9), "ridge": (10, -68, 2.1),
    "wind_pass": (27, -70, 2.1), "gate_approach": (6, -81, 2.2),
    "arena": (0, -86, 2.0), "guixu_fire": (3.9, -83, 1.2),
}
MOVES = {"north": ("w",), "south": ("s",), "west": ("a",), "east": ("d",),
         "nw": ("w", "a"), "ne": ("w", "d"), "sw": ("s", "a"), "se": ("s", "d")}
COMPASS = {"北": "north", "东北": "ne", "东": "east", "东南": "se",
           "南": "south", "西南": "sw", "西": "west", "西北": "nw"}
COMMON = {"move", "look", "press", "click", "wait", "stop"}
STATE_ONLY = {"menu", "waypoint", "goto", "bond", "fight", "interact", "mount"}
TELEGRAPH = ("伏身直扑", "甩首横扫", "蓄力碎地", "将扑击", "将踏落", "离开风线")


def validate(value, mode):
    if not isinstance(value, dict):
        raise ValueError("decision must be an object")
    action = value.get("action")
    target = value.get("target", "")
    reason = value.get("reason", "")
    if not all(isinstance(x, str) for x in (action, target, reason)):
        raise ValueError("action, target and reason must be strings")
    action, target = action.lower(), target.lower()
    if action not in COMMON and (mode == "vision_ai" or action not in STATE_ONLY):
        raise ValueError("unsupported action for this observation mode")
    choices = {
        "move": MOVES, "look": {"left", "right"}, "press": KEYS, "goto": LANDMARKS,
        "fight": {"counter", "pressure", "partner"},
        "menu": {"new", "continue", "practice", "restart", "retry", "resume", "title", "quit", "save", "back"},
    }
    if action in choices and target not in choices[action]:
        raise ValueError("invalid action target")
    seconds = value.get("seconds", 2)
    if isinstance(seconds, bool) or not isinstance(seconds, (int, float)) or not math.isfinite(seconds):
        raise ValueError("seconds must be finite")
    normalized = {"action": action, "target": target, "seconds": max(0.18, min(float(seconds), 7.0)),
                  "reason": reason[:200]}
    if action == "click":
        for axis in ("x", "y"):
            number = value.get(axis)
            if isinstance(number, bool) or not isinstance(number, (int, float)) or not 0.02 <= number <= 0.98:
                raise ValueError("click coordinates must be normalized in the client")
            normalized[axis] = number
    return normalized


def walk_keys(dx, dz, yaw):
    # Transform a world compass direction into the avatar's camera-relative WASD.
    x = dx * math.cos(yaw) - dz * math.sin(yaw)
    z = dx * math.sin(yaw) + dz * math.cos(yaw)
    larger = max(abs(x), abs(z))
    if larger < 0.001:
        return ()
    keys = []
    if abs(z) > larger * 0.39:
        keys.append("s" if z > 0 else "w")
    if abs(x) > larger * 0.39:
        keys.append("d" if x > 0 else "a")
    return keys


def public_screen(observation):
    return observation.get("screen") or {}


def waypoint_dir(hud):
    message = hud.get("waypoint", "")
    direction = message.split()[0] if message.split() else ""
    return COMPASS.get(direction)


def key_vector(direction):
    keys = MOVES.get(direction, ())
    return int("d" in keys) - int("a" in keys), int("s" in keys) - int("w" in keys)


class ThreatReflex:
    """One defensive response to a visible tell while no strategy is executing."""

    DELAY = {"伏身直扑": 0.44, "甩首横扫": 0.54, "蓄力碎地": 0.76}

    def __init__(self):
        self.cue = ""
        self.started = 0.0
        self.last_roll = 0.0
        self.rolled = False

    def reset(self):
        self.cue = ""
        self.rolled = False

    def tick(self, driver, observation, on_trigger):
        screen = public_screen(observation)
        hud = screen.get("hud", {})
        motion = screen.get("self_motion", {})
        hint = hud.get("hint", "")
        cue = next((word for word in self.DELAY if word in hint), "")
        if screen.get("page") != "playing" or not motion or not cue:
            if self.cue:
                driver.release()
                self.reset()
            return
        now = time.monotonic()
        if self.cue != cue:
            self.cue, self.started, self.rolled = cue, now, False
            on_trigger("reflex_cue", cue=cue, basis="visible_hud")
        foe = screen.get("visible_target") or {}
        bearing = foe.get("bearing", -motion["camera_heading"])
        dx, dz = math.sin(bearing), -math.cos(bearing)
        if cue == "伏身直扑":
            direction = (-dz, dx)
        else:
            direction = (-dx, -dz)
        driver.set_keys(walk_keys(*direction, motion["camera_heading"]))
        if not self.rolled and now - self.started >= self.DELAY[cue] and now - self.last_roll >= 0.96:
            driver.tap("space")
            self.rolled = True
            self.last_roll = now
            on_trigger("reflex_dodge", cue=cue, basis="visible_hud")


class Skill:
    def __init__(self, decision):
        self.plan = decision
        self.start = time.monotonic()
        self.until = self.start + decision["seconds"]
        self.next_tap = self.start
        self.next_move_check = self.start + 0.8
        self.last_position = None
        self.stalls = 0
        self.detours = 0
        self.detour_until = 0.0
        self.last_dodge = 0.0
        self.last_art = 0.0

    def tick(self, driver, observation):
        plan = self.plan
        action, target = plan["action"], plan["target"]
        now = time.monotonic()
        screen = public_screen(observation)
        hud = screen.get("hud") or {}
        motion = screen.get("self_motion") or {}
        if action == "stop":
            return "requested_stop"
        if action == "click":
            driver.click(plan["x"], plan["y"])
            return "click_sent"
        if action == "press":
            driver.tap(target)
            return "press_sent"
        if action == "menu":
            button = next((b for b in screen.get("buttons", []) if b["action"] == target), None)
            if button is None:
                return "button_not_visible"
            if button.get("focused"):
                driver.tap("enter")
                return "menu_enter_sent"
            driver.click(button["x"], button["y"])
            return "menu_click_sent"
        if now >= self.until:
            return "skill_time_limit"
        if action == "wait":
            return None
        if action in {"move", "look"}:
            driver.set_keys(MOVES[target] if action == "move" else (target,))
            return None
        if screen.get("page") != "playing" or not motion:
            return "play_view_required"
        hint = hud.get("hint", "")
        if action == "interact":
            if not re.match(r"^(E\s|已燃\s+·\s+E\s)", hint):
                return "no_visible_interaction_prompt"
            driver.tap("e")
            return "interaction_sent"
        if action == "mount":
            status = hud.get("status", "")
            if "鞍中" in status:
                return None
            if not re.search(r"R\s+上鞍", status):
                return "already_mounted" if motion["mounted"] else "no_visible_mount_prompt"
            driver.tap("r")
            return "mount_sent"
        if action in {"goto", "waypoint"}:
            return self.navigate(driver, now, motion, hud, target if action == "goto" else None)
        return self.engage(driver, now, hud, motion, screen.get("visible_target") or {})

    def navigate(self, driver, now, motion, hud, target):
        x, z = motion["position_xz"]
        if target:
            tx, tz, radius = LANDMARKS[target]
            dx, dz = tx - x, tz - z
            if math.hypot(dx, dz) <= radius:
                return "waypoint_reached"
        else:
            direction = waypoint_dir(hud)
            distance = re.search(r"(\d+)\s*米", hud.get("waypoint", ""))
            if not direction or (distance and int(distance[1]) <= 3):
                return "hud_waypoint_near_or_missing"
            dx, dz = key_vector(direction)
        if self.last_position is None:
            self.last_position = (x, z)
        if now < self.detour_until:
            sign = 1 if self.detours % 2 else -1
            driver.set_keys(walk_keys(-dz * sign, dx * sign, motion["camera_heading"]))
            return None
        if now >= self.next_move_check:
            self.stalls = self.stalls + 1 if math.dist((x, z), self.last_position) < 0.27 else 0
            self.last_position = (x, z)
            self.next_move_check = now + 0.75
        if self.stalls >= 2:
            if self.detours >= 2:
                return "progress_blocked"
            self.detours += 1
            self.stalls = 0
            self.detour_until = now + 0.75
        driver.set_keys(walk_keys(dx, dz, motion["camera_heading"]))
        return None

    def engage(self, driver, now, hud, motion, foe):
        hint = hud.get("hint", "")
        target = hud.get("target", "")
        bonding = self.plan["action"] == "bond"
        tactic = self.plan["target"]
        if bonding and hint.startswith("E ") and "结契" in hint:
            driver.set_keys(())
            driver.tap("e")
            return "bond_input_sent"
        if bonding and "尚无异兽" not in hud.get("party", "") and not target:
            return "visible_target_lost"
        if not foe:
            driver.set_keys(("right",))
            return None
        yaw = motion["camera_heading"]
        bearing = foe.get("bearing")
        distance = foe.get("range", 20.0)
        if bearing is None:
            steer = "left" if foe["x"] < 0.46 else "right"
            driver.set_keys((steer,) if abs(foe["x"] - 0.5) > 0.10 else ("w",))
            return None
        dx, dz = math.sin(bearing), -math.cos(bearing)
        risky = any(text in hint for text in TELEGRAPH)
        if risky and now - self.last_dodge > 1.05:
            driver.set_keys(walk_keys(-dz, dx, yaw))
            driver.tap("space")
            self.last_dodge = now
            return None
        if now - self.last_dodge < 0.35:
            return None
        if tactic == "partner" and distance < 8 and now - self.last_art > 4.9:
            if hud.get("status", "").startswith("F ") and "秒" not in hud["status"]:
                driver.tap("f")
                self.last_art = now
        if bonding and hud.get("target_health_fraction", 1.0) < 0.44:
            driver.set_keys(walk_keys(dx, dz, yaw) if distance > 2.7 else ())
            return None
        body_bearing = -motion["body_heading"]
        facing_error = abs(math.atan2(math.sin(bearing - body_bearing), math.cos(bearing - body_bearing)))
        if distance > (3.5 if "裂碑狰" in target else 2.3) or facing_error > 0.56:
            driver.set_keys(walk_keys(dx, dz, yaw))
            return None
        if tactic == "counter" and risky:
            driver.set_keys(walk_keys(-dz, dx, yaw))
            return None
        driver.set_keys(())
        if now >= self.next_tap:
            driver.tap("j")
            self.next_tap = now + 0.62
        return None
