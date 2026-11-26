#!/usr/bin/env bash
# Writes the result of a Prove run into issues/crash-kinds.json: an entry is proven when every job it names is green.
# Nothing is ticked by hand. Needs gh and jq.
# Usage: scripts/record-proof.sh <owner>/<repo> <prove run id> <time limit run id>
set -euo pipefail
repo="${1:?usage: record-proof.sh <owner>/<repo> <prove run id> <time limit run id>}"
cd "$(dirname "$0")/.."
jobs="$(mktemp)"
{
  gh api "repos/$repo/actions/runs/$2/jobs?per_page=100" --jq '.jobs[] | {kind: .name, ok: (.conclusion == "success"), url: .html_url}'
  # The job that hits its time limit is cancelled by design; the job after it checks that its artifact arrived.
  gh api "repos/$repo/actions/runs/$3/jobs?per_page=100" --jq '.jobs[] | select(.name == "check") | {kind: "time-limit", ok: (.conclusion == "success"), url: .html_url}'
} | jq -s . > "$jobs"
jq --slurpfile jobs "$jobs" '
  map(. as $entry
    | ([$entry.prove[] as $kind | $jobs[0][] | select(.kind == $kind)]) as $found
    | .proven = (($entry.prove | length) > 0 and ($found | length) == ($entry.prove | length) and ($found | all(.ok)))
    | .proof = [$found[] | select(.ok) | {kind, url}])
' issues/crash-kinds.json > issues/crash-kinds.json.new
mv issues/crash-kinds.json.new issues/crash-kinds.json
jq -r '"\([.[] | select(.proven)] | length) of \(length) proven"' issues/crash-kinds.json
