"""Aggregate ai_player run.json files into a cross-model comparison report.

Separates three causes of poor playtest outcomes:
- model decision quality (rejected/invalid decisions, repeated stalls),
- local controller capacity (accepted plans that failed to change state),
- game difficulty (deaths, blocked progress at a fixed milestone).
"""

import argparse
import collections
import json
from pathlib import Path
import sys


STAGE_ORDER = ["title", "first_trace", "fox_glade", "fork", "camp", "gate", "guardian", "guixu_fire", "complete"]


def stage_of(result):
    counts = result.get("game_counts") or {}
    attempts = result.get("game_attempts") or []
    if result.get("outcome") == "chapter_complete" or any(a.get("outcome") == "complete" for a in attempts):
        return "complete"
    milestones = [a.get("milestones") or [] for a in attempts]
    flat = [m.get("data", {}).get("id") or m.get("event") for group in milestones for m in group]
    for stage in reversed(STAGE_ORDER[:-1]):
        if any(stage in str(m) for m in flat):
            return stage
    if counts.get("bond"):
        return "fox_glade"
    if counts.get("trace"):
        return "first_trace"
    return "title" if not counts.get("input") else "first_trace"


def classify_failure(result):
    outcome = result.get("outcome")
    if outcome == "chapter_complete":
        return "none"
    if outcome in {"startup_or_input_interrupted", "input_or_focus_lost"}:
        return "controller_or_environment"
    errors = result.get("errors") or {}
    total_err = sum(errors.values())
    asked = max(result.get("decisions_requested", 0), 1)
    if total_err / asked > 0.35:
        return "model_decision"
    counts = result.get("game_counts") or {}
    if counts.get("death"):
        return "game_difficulty"
    return "goal_stall"


def load(path):
    data = json.loads(path.read_text(encoding="utf-8-sig"))
    data["_path"] = str(path)
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("runs", nargs="+", type=Path, help="run.json files or batch.json manifests")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()

    results = []
    for item in args.runs:
        if item.name == "batch.json":
            manifest = json.loads(item.read_text(encoding="utf-8"))
            for entry in manifest.get("runs", []):
                if entry.get("result"):
                    row = dict(entry["result"])
                    row["_batch"] = manifest["batch"]
                    row["_name"] = f"{entry['name']}.r{entry['replicate']}"
                    results.append(row)
        else:
            results.append(load(item))
    if not results:
        parser.exit(2, "no run results found\n")

    rows = []
    for r in results:
        usage = r.get("usage") or {}
        driver = r.get("driver_counts") or {}
        counts = r.get("game_counts") or {}
        rows.append({
            "name": r.get("_name") or r.get("_path", "").split("/")[-2][:12],
            "model": r.get("model") or "script",
            "source": r.get("source"),
            "outcome": r.get("outcome"),
            "stage": stage_of(r),
            "failure_cause": classify_failure(r),
            "decisions": r.get("decisions_requested"),
            "accepted": r.get("decisions_accepted"),
            "errors": r.get("errors"),
            "deaths": counts.get("death", 0),
            "bonds": counts.get("bond", 0),
            "prompt_tokens": usage.get("prompt_tokens"),
            "completion_tokens": usage.get("completion_tokens"),
            "est_cost": r.get("estimated_cost"),
            "elapsed_s": r.get("elapsed_s"),
            "path": r.get("_path"),
        })

    by_model = collections.defaultdict(list)
    for row in rows:
        by_model[(row["source"], row["model"])].append(row)

    report = {"runs": rows, "by_condition": {}}
    for key, group in sorted(by_model.items()):
        complete = sum(1 for g in group if g["stage"] == "complete")
        report["by_condition"]["/".join(key)] = {
            "runs": len(group),
            "chapter_complete": complete,
            "best_stage": max((g["stage"] for g in group), key=lambda s: STAGE_ORDER.index(s) if s in STAGE_ORDER else -1),
            "failure_causes": dict(collections.Counter(g["failure_cause"] for g in group)),
            "avg_decisions": round(sum(g["decisions"] or 0 for g in group) / len(group), 1),
            "avg_accept_rate": round(sum((g["accepted"] or 0) / max(g["decisions"] or 1, 1) for g in group) / len(group), 3),
            "total_prompt_tokens": sum(g["prompt_tokens"] or 0 for g in group),
            "total_completion_tokens": sum(g["completion_tokens"] or 0 for g in group),
            "total_est_cost": sum(g["est_cost"] or 0 for g in group),
        }

    text = json.dumps(report, ensure_ascii=False, indent=2)
    if args.output:
        args.output.write_text(text + "\n", encoding="utf-8")
    print(text)


if __name__ == "__main__":
    main()
