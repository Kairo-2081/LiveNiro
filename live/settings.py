"""Print `export LN_...` lines for the LiveNiro step in a repo's workflows.

A live session should start the app the same way the README recording does, so it reuses the
step's inputs. Scripts (actions, scenes) are left out: in a live session the visitor plays.
Usage: settings.py <repo dir> [project path]
"""
import glob
import os
import shlex
import sys

import yaml

KEYS = ["path", "stack", "setup", "build", "run", "window", "wait-timeout", "warmup",
        "terminal", "web-path", "services", "screen"]


def steps(repo):
    for f in sorted(glob.glob(os.path.join(repo, ".github/workflows/*.y*ml"))):
        try:
            doc = yaml.safe_load(open(f, encoding="utf-8")) or {}
        except (OSError, yaml.YAMLError):
            continue
        for job in (doc.get("jobs") or {}).values():
            for step in (job or {}).get("steps") or []:
                if "liveniro" in str((step or {}).get("uses", "")).lower():
                    yield step.get("with") or {}


def main():
    repo = sys.argv[1]
    want = sys.argv[2].strip("./") if len(sys.argv) > 2 and sys.argv[2] else ""
    found = list(steps(repo))
    pick = next((w for w in found if str(w.get("path", ".")).strip("./") == want), None)
    if pick is None and not want and found:
        pick = found[0]
    for key in KEYS:
        val = (pick or {}).get(key)
        if val is None or "${{" in str(val):
            continue
        print(f"export LN_{key.upper().replace('-', '_')}={shlex.quote(str(val))}")


if __name__ == "__main__":
    main()
