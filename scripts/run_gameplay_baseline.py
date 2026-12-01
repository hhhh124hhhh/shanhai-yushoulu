"""Run and compare the existing Godot checks and standard gameplay scenarios."""

import argparse
from collections import Counter
from datetime import datetime, timezone
from hashlib import file_digest, sha256
import json
from math import hypot
import os
from pathlib import Path
import platform
import re
import subprocess

from analyze_playtest import analyze, read_events


ROOT = Path(__file__).resolve().parents[1]
TESTS = {
    "interactions": ("check_player_interactions", (), "PLAYER INPUT CHECKS count=36 passed=true", "normal_input"),
    "progression": ("check_playtest_log", (), "PLAYER TELEMETRY INPUT PASS", "normal_input"),
    "revive": ("check_gameplay_regressions", ("--baseline-revive",), "BASELINE INPUT CHECKS", "normal_input"),
    "camp": ("check_tinglan_camp", (), "BASELINE INPUT CHECKS", "normal_input"),
    "mount": ("check_gameplay_regressions", ("--baseline-mount",), "BASELINE INPUT CHECKS", "normal_input"),
    "routes": ("check_gameplay_regressions", ("--baseline-routes",), "BASELINE INPUT CHECKS", "normal_input"),
    "pressure": ("check_gameplay_regressions", ("--baseline-pressure",), "BASELINE INPUT CHECKS", "simulated_strategy"),
    "reactive": ("check_gameplay_regressions", ("--baseline-reactive",), "BASELINE INPUT CHECKS", "simulated_strategy"),
    "solo": ("check_combat_baseline", ("--duel-showcase",), "AUDIT frames=", "internal_probe"),
    "fox": ("check_combat_baseline", ("--fox-duel-showcase",), "AUDIT frames=", "internal_probe"),
    "pages": ("check_pages", (), "PAGES PASS:", "internal_probe"),
    "polish": ("check_release_polish", (), "RELEASE POLISH", "internal_probe"),
    "render": ("check_gameplay_regressions", ("--baseline-render",), "BASELINE INPUT CHECKS", "graphics_probe"),
}


def digest(path):
    with path.open("rb") as stream:
        return file_digest(stream, "sha256").hexdigest()


def save_json(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def source_identity(project):
    files = {path.relative_to(project).as_posix(): digest(path)
             for path in sorted(project.iterdir()) if path.is_file()
             and path.suffix in {".gd", ".gdshader", ".tscn", ".tres", ".godot", ".cfg"}}
    return {"root_source_files": files, "root_source_sha256": sha256(json.dumps(files, sort_keys=True).encode()).hexdigest()}


def event_metrics(rows):
    data = [(row["event"], row["data"]) for row in rows]
    events = Counter(name for name, _ in data)
    player_hits = [entry for name, entry in data if name == "damage" and entry.get("target") == "player"]
    samples = [entry for name, entry in data if name == "state_sample"]
    return {
        "events": dict(events),
        "simulated_ms": max((row["play_ms"] for row in rows), default=0),
        "encounter_damage_taken": round(sum(hit.get("amount", 0) for hit in player_hits), 3),
        "damage_by_attacker": dict(Counter(str(entry.get("attacker")) for entry in player_hits)),
        "staff_results": dict(Counter(entry.get("status", "?") for name, entry in data if name == "staff_result")),
        "route_ids": sorted({entry["id"] for name, entry in data if name == "route_taken"}),
        "growth": [entry for name, entry in data if name == "growth"],
        "save_results": dict(Counter(f'{entry.get("operation")}:{entry.get("status")}' for name, entry in data if name == "save_io")),
        "last_sample": {key: samples[-1].get(key) for key in ("hp", "fruit", "tokens", "position", "party", "mounted", "checkpoint")} if samples else None,
    }


def regression_signals(rows):
    retry = None
    camp_hits = []
    motion = ""
    drive_at = -1001
    anchor = None
    longest = None
    for row in rows:
        name, data, ms = row["event"], row["data"], row["play_ms"]
        if name == "death_resolution" and data.get("resolution") == "retry":
            position = data.get("state", {}).get("position")
            retry = (row, position) if position else None
        elif name in {"scene_enter", "death"}:
            retry = None
            anchor = None
            motion = ""
            drive_at = -1001
        elif retry and name == "damage" and data.get("target") == "player" and data.get("position"):
            start, position = retry
            elapsed = ms-start["play_ms"]
            offset = ground_distance(position, data["position"])
            if 0 < elapsed <= 15000 and offset <= 3:
                camp_hits.append({"retry_seq": start["seq"], "hit_seq": row["seq"], "attacker": data.get("attacker"),
                                  "since_retry_ms": elapsed, "meters_from_retry": round(offset, 3), "damage": data["amount"]})
        if name == "movement_input":
            motion = data.get("held", "")
            if motion:
                drive_at = ms
        if name != "state_sample":
            continue
        if motion:
            drive_at = ms
        position = data.get("position")
        if not position or not data.get("mounted") or data.get("boarding") or ms-drive_at > 1000:
            anchor = None
            continue
        if anchor is None or ground_distance(anchor[0]["data"]["position"], position) > 0.2 or ms-anchor[1] > 1100:
            anchor = (row, ms)
            continue
        start = anchor[0]
        anchor = (start, ms)
        elapsed = ms-start["play_ms"]
        if longest is None or elapsed > longest["drive_stall_ms"]:
            longest = {"start_seq": start["seq"], "end_seq": row["seq"], "drive_stall_ms": elapsed,
                       "origin": start["data"]["position"]}
    return {"damage_near_retry_in_15s": camp_hits, "longest_mounted_held_input_plateau": longest}


def ground_distance(a, b):
    return hypot(a[0]-b[0], a[2]-b[2])


def summarize_events(raw, output):
    rows, issues = read_events(raw)
    report = analyze(rows, issues, 0.0)
    save_json(output, report)
    return {"events_file": str(raw), "events_sha256": digest(raw), "analysis": str(output),
            "session": report["session"], "source": report["source"], "build": report["build"],
            "issues": report["issues"], "metrics": event_metrics(rows), "regression_signals": regression_signals(rows)}


def run_test(name, args, result_dir):
    script, flags, marker, kind = TESTS[name]
    case = result_dir / name
    profile = case / "profile"
    profile.mkdir(parents=True)
    log = case / "godot.log"
    stdout = case / "stdout.log"
    launch = [str(args.engine), "--path", str(args.project), "--log-file", str(log)]
    if kind == "graphics_probe":
        launch += ["--resolution", "1280x720"]
    else:
        launch += ["--headless", "--fixed-fps", "60"]
    launch += ["--script", str(ROOT / "scripts" / f"{script}.gd"), "--", "--playtest-test", *flags]
    env = {**os.environ, "APPDATA": str(profile), "LOCALAPPDATA": str(profile)}
    result = {"kind": kind, "command": launch, "assertions": [], "metrics": {}, "telemetry": [],
              "log": str(stdout), "engine_log": str(log)}
    with stdout.open("wb") as stream:
        try:
            result["exit_code"] = subprocess.run(launch, env=env, stdout=stream, stderr=subprocess.STDOUT,
                                                 timeout=args.timeout, check=False).returncode
        except (subprocess.TimeoutExpired, OSError) as error:
            result.update(status="unverified", reason=str(error))
    output = stdout.read_text(encoding="utf-8", errors="replace")
    result["stdout_sha256"] = digest(stdout)
    result["assertions"] = [{"status": match[1].lower(), "name": match[2]}
                            for match in re.finditer(r"^INPUT (PASS|FAIL) (.*)$", output, re.M)]
    for line in output.splitlines():
        if line.startswith("BASELINE_METRIC "):
            result["metrics"].update(json.loads(line.removeprefix("BASELINE_METRIC ")))
        if line.startswith("AUDIT "):
            for key, value in re.findall(r"(\w+)=([^ ]+)", line):
                stripped = value.removesuffix("m")
                result["metrics"][key] = json.loads(stripped)
    for index, raw in enumerate(sorted(profile.rglob("events.jsonl")), 1):
        try:
            result["telemetry"].append(summarize_events(raw, case / f"analysis-{index}.json"))
        except (ValueError, KeyError, OSError) as error:
            result.setdefault("evidence_errors", []).append(str(error))
    if "status" not in result:
        if "SCRIPT ERROR" in output or "Parse Error" in output or marker not in output:
            result.update(status="unverified", reason="Runtime error or completion marker absent")
        elif result["exit_code"] != 0 or any(row["status"] == "fail" for row in result["assertions"]):
            result["status"] = "fail"
        elif (kind != "internal_probe" and not any(row["source"] == "automated_test" for row in result["telemetry"])):
            result.update(status="unverified", reason="No linked automated_test telemetry")
        else:
            result["status"] = "pass"
    return result


def compare(old, new):
    result = {}
    compatible = old["engine_sha256"] == new["engine_sha256"] and old["machine"] == new["machine"]
    for name in sorted(set(old["cases"]) | set(new["cases"])):
        before, after = old["cases"].get(name, {}), new["cases"].get(name, {})
        shared = set(before.get("metrics", {})) & set(after.get("metrics", {}))
        same_test = old["test_sha256"].get(name) == new["test_sha256"].get(name)
        deltas = {}
        same_graphics = compatible and all(before.get("metrics", {}).get(key) == after.get("metrics", {}).get(key)
                                          for key in ("adapter", "renderer", "viewport"))
        if same_test and (name != "render" or same_graphics):
            for key in sorted(shared):
                a, b = before["metrics"][key], after["metrics"][key]
                if type(a) in (int, float) and type(b) in (int, float):
                    deltas[key] = round(b-a, 6)
            for field in ("encounter_damage_taken", "simulated_ms"):
                a = [entry["metrics"][field] for entry in before.get("telemetry", [])]
                b = [entry["metrics"][field] for entry in after.get("telemetry", [])]
                if len(a) == len(b) == 1:
                    deltas[field] = round(b[0]-a[0], 6)
        result[name] = {"before": before.get("status", "unverified"), "after": after.get("status", "unverified"),
                        "same_test": same_test, "numeric_deltas": deltas}
    return {"from": old["label"], "to": new["label"], "same_engine_and_host_signature": compatible, "cases": result}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=ROOT)
    parser.add_argument("--engine", type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--label")
    parser.add_argument("--cases", nargs="+", choices=TESTS, default=list(TESTS))
    parser.add_argument("--timeout", type=int, default=180)
    parser.add_argument("--compare", type=Path, help="Previous baseline.json for the same protocol")
    parser.add_argument("--audit-logs", type=Path, nargs="+", help="Only index existing events.jsonl files under --output")
    args = parser.parse_args()
    if not args.audit_logs and (args.engine is None or args.label is None):
        parser.error("--engine and --label are required when running the game")
    args.output = args.output.resolve()
    args.output.mkdir(parents=True, exist_ok=False)
    if args.audit_logs:
        audits = [summarize_events(path.resolve(strict=True), args.output / f"analysis-{index}.json")
                  for index, path in enumerate(args.audit_logs, 1)]
        save_json(args.output / "log-audit.json", audits)
        return 0
    args.engine = args.engine.resolve(strict=True)
    args.project = args.project.resolve(strict=True)
    interaction_digest = digest(ROOT / "scripts" / "check_player_interactions.gd")
    report = {"schema": 1, "label": args.label, "created_utc": datetime.now(timezone.utc).isoformat(),
              "project": str(args.project), "machine": f"{platform.platform()} {platform.processor()}", "engine": str(args.engine),
              "engine_sha256": digest(args.engine), **source_identity(args.project), "cases": {},
              "test_sha256": {name: sha256((digest(ROOT / "scripts" / f"{script}.gd") + interaction_digest
                                           + repr(flags)).encode()).hexdigest()
                              for name, (script, flags, _, _) in TESTS.items()}}
    for name in dict.fromkeys(args.cases):
        result = run_test(name, args, args.output)
        report["cases"][name] = result
        save_json(args.output / "baseline.json", report)
        print(f"{name}: {result['status']}", flush=True)
    if args.compare:
        old = json.loads(args.compare.read_text(encoding="utf-8"))
        save_json(args.output / "comparison.json", compare(old, report))
    return 1 if any(row["status"] == "fail" for row in report["cases"].values()) else (
        2 if any(row["status"] == "unverified" for row in report["cases"].values()) else 0)


if __name__ == "__main__":
    raise SystemExit(main())
