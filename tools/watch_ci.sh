#!/usr/bin/env bash
# Waits for the CI run of a commit (default: HEAD) and reports its jobs.
set -euo pipefail
sha=$(git rev-parse "${1:-HEAD}")
repo="repos/boucherlfg/bossfight"

for _ in $(seq 120); do
  run=$(gh api "$repo/actions/runs?head_sha=$sha" \
    --jq '.workflow_runs[0] // empty | "\(.id) \(.status) \(.conclusion)"')
  read -r id status conclusion <<<"$run" || true
  if [[ "${status:-}" == completed ]]; then
    echo "CI $conclusion: run $id"
    gh api "$repo/actions/runs/$id/jobs" \
      --jq '.jobs[] | "\(.name) [\(.id)]: \(.conclusion)", (.steps[] | select(.conclusion == "failure") | "  failed step: \(.name)")'
    [[ "$conclusion" == success ]]
    exit
  fi
  sleep 15
done
echo "Timed out waiting for CI on $sha" >&2
exit 2
