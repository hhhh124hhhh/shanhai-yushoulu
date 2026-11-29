"""Run a batch of AI playtest configurations against the same game build.

Each configuration launches the normal client through scripts/ai_player.py with
identical operation permissions and time budgets. Results land in one batch
directory for scripts/compare_playtests.py. Runs are sequential: the desktop
game keeps a single foreground instance.
"""

import argparse
import json
from pathlib import Path
import subprocess
import sys
import time
from uuid import uuid4


DEFAULT_GAME = Path("build/Qingqiu-AI-Player-R1/windows/Shanhai-Qingqiu-AI-Player-R1.exe")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", type=Path, default=DEFAULT_GAME)
    parser.add_argument("--configs", type=Path, required=True,
                        help="JSON list of config objects; keys map to ai_player.py flags")
    parser.add_argument("--output", type=Path, default=Path("build/AI-Player-Work/runs"))
    parser.add_argument("--repeat", type=int, default=1, help="Replicate each config N times")
    args = parser.parse_args()

    batch = args.output / time.strftime("%Y%m%d-%H%M%S")
    batch.mkdir(parents=True)
    configs = json.loads(args.configs.read_text(encoding="utf-8"))
    if not isinstance(configs, list) or not configs:
        parser.exit(2, "configs must be a non-empty JSON list\n")

    manifest = {"batch": batch.name, "game": str(args.game), "started": time.time(), "runs": []}
    (batch / "batch.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")

    failures = 0
    for config in configs:
        name = config.pop("name")
        for replicate in range(args.repeat):
            run_out = batch / f"{name}.r{replicate}"
            cmd = [sys.executable, "scripts/ai_player.py", "--game", str(args.game),
                   "--output", str(run_out), "--driver", config.pop("driver", "game_events"),
                   "--mode", config.pop("mode", "state")]
            for key, value in config.items():
                flag = "--" + key.replace("_", "-")
                if isinstance(value, bool):
                    if value:
                        cmd.append(flag)
                else:
                    cmd.extend([flag, str(value)])
            started = time.time()
            print(f"[batch] {name}.r{replicate}: {' '.join(cmd)}", flush=True)
            proc = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
            elapsed = round(time.time() - started, 1)
            run_json = None
            for line in proc.stdout.splitlines():
                candidate = line.strip()
                if candidate.startswith("{") and candidate.endswith("}"):
                    try:
                        run_json = json.loads(candidate)
                    except ValueError:
                        pass
            entry = {"name": name, "replicate": replicate, "returncode": proc.returncode,
                     "elapsed_s": elapsed, "cmd": cmd,
                     "stdout_tail": proc.stdout[-1200:], "stderr_tail": proc.stderr[-1200:]}
            if run_json:
                entry["result"] = run_json
                if (run_out / run_json.get("run", "") / "run.json").is_file():
                    entry["run_json"] = str(run_out / run_json["run"] / "run.json")
            else:
                failures += 1
            manifest["runs"].append(entry)
            (batch / "batch.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")

    manifest["finished"] = time.time()
    (batch / "batch.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(batch)
    return 0 if failures == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
