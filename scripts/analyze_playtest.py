"""Rebuild a playtest report from the append-only game event stream."""

import argparse
import collections
import json
import math
from pathlib import Path


def read_events(path):
    rows = []
    issues = []
    with path.open(encoding="utf-8") as stream:
        for line_no, line in enumerate(stream, 1):
            try:
                row = json.loads(line)
            except json.JSONDecodeError:
                issues.append(f"Line {line_no}: invalid or incomplete JSON")
                continue
            keys = ("session", "schema", "build", "seq", "ms", "play_ms", "attempt", "event", "data")
            if not isinstance(row, dict) or not all(key in row for key in keys):
                issues.append(f"Line {line_no}: missing event fields")
                continue
            if row["schema"] != 1:
                raise ValueError(f"Unsupported schema at line {line_no}: {row['schema']}")
            if not isinstance(row["data"], dict):
                issues.append(f"Line {line_no}: invalid data")
                continue
            if rows and (row["session"], row["build"]) != (rows[0]["session"], rows[0]["build"]):
                raise ValueError(f"Different session or build at line {line_no}")
            expected = rows[-1]["seq"] + 1 if rows else 1
            if row["seq"] != expected:
                issues.append(f"Line {line_no}: sequence {row['seq']}, expected {expected}")
            rows.append(row)
    if not rows:
        raise ValueError("No valid events")
    return rows, issues


def report_attempt(rows):
    by_event = collections.defaultdict(list)
    for row in rows:
        by_event[row["event"]].append(row)
    start = next(iter(by_event["attempt_start"]), rows[0])
    end = next(iter(by_event["attempt_end"]), rows[-1])
    by_event = collections.defaultdict(list, {
        name: [r for r in events if start["seq"] <= r["seq"] <= end["seq"]]
        for name, events in by_event.items()
    })
    samples = by_event["state_sample"]
    regions_ms = collections.Counter()
    modes_ms = collections.Counter()
    combat_ms = 0
    distance = 0.0
    for current, following in zip(samples, samples[1:]):
        state = current["data"]
        dt = min(following["play_ms"] - current["play_ms"], 550)
        regions_ms[state["region"]] += dt
        mode = str(state["active"]) if state["mounted"] else "foot"
        modes_ms[mode] += dt
        combat_ms += dt if state["engaged"] else 0
        distance += math.dist(state["position"], following["data"]["position"])

    damage_by_source = collections.Counter()
    incoming_by_move = collections.Counter()
    for row in by_event["damage"]:
        data = row["data"]
        target = incoming_by_move if data["target"] == "player" else damage_by_source
        target[data["source"]] += data["amount"]
    results = collections.Counter()
    for event in ("staff_result", "dodge_result", "art_request", "partner_art",
                  "guardian_attack", "ride_result", "stone_result", "interaction"):
        for row in by_event[event]:
            data = row["data"]
            result = data.get("result", data.get("status", "commit"))
            results[f"{event}.{result}"] += 1
    milestone_events = {"region_enter", "chapter_milestone", "route_taken", "bond", "trace",
                        "beast_defeated", "shrine", "growth", "save_io", "stone_result"}
    return {
        "id": start["attempt"], "reason": start["data"].get("reason"), "mode": start["data"].get("mode"),
        "outcome": end["data"].get("outcome", "open"),
        "range_seq": [start["seq"], end["seq"]],
        "play_ms": end["play_ms"] - start["play_ms"],
        "sampled_combat_ms": combat_ms, "sampled_regions_ms": dict(regions_ms),
        "sampled_travel_modes_ms": dict(modes_ms), "path_m_approx": round(distance, 2),
        "input_counts": dict(collections.Counter(r["data"]["action"] for r in by_event["input"])),
        "results": dict(results), "damage_dealt": dict(damage_by_source),
        "damage_taken": dict(incoming_by_move),
        "first_sample": samples[0]["data"] if samples else None,
        "last_sample": samples[-1]["data"] if samples else None,
        "milestones": [row for row in rows if row["event"] in milestone_events
                       and start["seq"] <= row["seq"] <= end["seq"]],
    }


def analyze(rows, issues, video_zero):
    grouped = collections.defaultdict(list)
    by_seq = {row["seq"]: row for row in rows}
    for row in rows:
        if row["attempt"]:
            grouped[row["attempt"]].append(row)

    deaths = []
    for row in rows:
        if row["event"] != "death":
            continue
        info = row["data"]
        resolution = next((r for r in rows if r["event"] == "death_resolution"
                           and r["data"]["death_seq"] == row["seq"]), None)
        recovery_end = next((r for r in rows if r["event"] == "death_recovery_end"
                             and r["data"]["death_seq"] == row["seq"]), None)
        end_seq = recovery_end["seq"] if recovery_end else (
            resolution["seq"] if resolution else rows[-1]["seq"])
        if resolution and resolution["data"]["resolution"] == "retry" and not recovery_end:
            later = [r for r in rows if r["seq"] >= resolution["seq"] and r["attempt"] == resolution["attempt"]
                     and r["play_ms"] <= resolution["play_ms"] + 6000]
            end_seq = later[-1]["seq"] if later else end_seq
        chain = [dict(r, video_s=round(r["ms"] / 1000 - video_zero, 3))
                 for r in rows if info["from_seq"] <= r["seq"] <= end_seq]
        deaths.append({"event": row, "fatal_damage": by_seq.get(info["hit_seq"]),
                       "resolution": resolution, "recovery_window_complete": recovery_end is not None,
                       "event_chain": chain})

    first, last = rows[0], rows[-1]
    return {
        "schema": 1, "session": first["session"], "build": first["build"],
        "source": first["data"].get("source"), "profile_id": first["data"].get("profile_id"),
        "started_utc_unix": first["data"].get("started_utc_unix"),
        "video_zero_session_s": video_zero, "clean_exit": last["event"] == "session_end",
        "issues": issues, "counts": dict(collections.Counter(row["event"] for row in rows)),
        "save_history": [row for row in rows if row["event"] == "save_io"],
        "attempts": [report_attempt(attempt) for attempt in grouped.values()],
        "deaths": deaths,
    }


def attach_ai(report, rows, path, video_zero):
    """Join test-driver decisions only to their own verified game session."""
    driver_file = path.with_name("ai_decisions.jsonl")
    if not driver_file.is_file():
        return
    run = rows[0]["data"].get("ai_run")
    if not run or report["source"] not in {"state_ai", "vision_ai", "scripted_ai"}:
        report["issues"].append("Driver trace has no corresponding AI session")
        return
    driver = []
    with driver_file.open(encoding="utf-8") as stream:
        for line_no, line in enumerate(stream, 1):
            try:
                event = json.loads(line)
                if event["run"] != run or event["session"] != report["session"] or event["source"] != report["source"]:
                    raise ValueError
                event["video_s"] = round(event["ms"] / 1000 - video_zero, 3)
                driver.append(event)
            except (KeyError, TypeError, ValueError):
                report["issues"].append(f"Driver line {line_no}: corrupt or from another session")
    ai_summary = path.with_name("ai_summary.json")
    summary = None
    if ai_summary.is_file():
        try:
            candidate = json.loads(ai_summary.read_text(encoding="utf-8"))
            if candidate["run"] == run and candidate["session"] == report["session"] and candidate["source"] == report["source"]:
                summary = candidate
        except (KeyError, TypeError, ValueError):
            report["issues"].append("Invalid AI summary")
    report["ai"] = {"run": run, "summary": summary, "decision_trace": driver}
    for death in report["deaths"]:
        chain = death["event_chain"]
        if chain:
            begin, end = chain[0]["ms"], chain[-1]["ms"]
            death["driver_events"] = [event for event in driver if begin <= event["ms"] <= end]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("session", type=Path, help="Session folder or events.jsonl file")
    parser.add_argument("--video-zero", type=float, default=0.0,
                        help="Session wall seconds corresponding to video time 0")
    parser.add_argument("--output", type=Path, help="Write JSON to this path instead of stdout")
    args = parser.parse_args()
    path = args.session / "events.jsonl" if args.session.is_dir() else args.session
    try:
        rows, issues = read_events(path)
        report = analyze(rows, issues, args.video_zero)
        attach_ai(report, rows, path, args.video_zero)
        result = json.dumps(report, ensure_ascii=False, indent=2)
        if args.output:
            args.output.write_text(result + "\n", encoding="utf-8")
        else:
            print(result)
    except (OSError, ValueError) as error:
        parser.exit(2, f"{error}\n")


if __name__ == "__main__":
    main()
