#!/usr/bin/env bash
# How long LiveNiro takes per stack, from a real Self-test run on GitHub's runners: each job
# installs the stack, builds the test app, launches it, records and encodes the GIF.
#
#   ./scripts/ci-timings.sh              # latest successful Self-test run on main
#   ./scripts/ci-timings.sh 46798461973  # a specific run
#   REPO=you/your-fork ./scripts/ci-timings.sh
#
# Needs the GitHub CLI (gh), signed in, and python3.
set -euo pipefail
REPO="${REPO:-Kairo-2081/LiveNiro}"
RUN="${1:-$(gh api "repos/$REPO/actions/workflows/self-test.yml/runs?branch=main&status=success&per_page=1" --jq '.workflow_runs[0].id')}"
SHA="$(gh api "repos/$REPO/actions/runs/$RUN" --jq '.head_sha[0:7]')"
echo "Self-test run $RUN on $SHA (https://github.com/$REPO/actions/runs/$RUN)"
gh api "repos/$REPO/actions/runs/$RUN/jobs?per_page=100" \
  --jq '.jobs[] | select(.conclusion=="success") | [.name, ((.completed_at|fromdateiso8601)-(.started_at|fromdateiso8601))] | @tsv' |
python3 -c '
import sys, statistics
rows = [l.rstrip("\n").split("\t") for l in sys.stdin if l.strip()]
# Only jobs that record an app; the summary check and the Run live test are left out.
rows = [(n, float(s)) for n, s in rows if n not in ("Self-test passed", "live")]
rows.sort(key=lambda r: r[1])
for name, s in rows:
    print(f"  {name:34s} {s:5.0f} s")
times = [s for _, s in rows]
print(f"  {len(times)} jobs: median {statistics.median(times):.0f} s, fastest {min(times):.0f} s, slowest {max(times):.0f} s")
'
