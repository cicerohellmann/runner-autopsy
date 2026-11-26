#!/usr/bin/env bash
# Rewrites the issue of every entry in issues/crash-kinds.json with its current state, and closes the proven ones.
# Needs gh and jq. Usage: scripts/sync-issues.sh <owner>/<repo>
set -euo pipefail
repo="${1:?usage: sync-issues.sh <owner>/<repo>}"
cd "$(dirname "$0")/.."
jq -c '.[]' issues/crash-kinds.json | while IFS= read -r kind; do
  number="$(jq -r .issue <<< "$kind")"
  body="$(jq -r '
    "**How it shows up**\n\(.shows)\n\n" +
    "**What the artifact contains**\n\(.capture)\n\n" +
    "**Plug and play**\n\({yes: "Yes, the two lines are enough.", setting: "With one setting.", no: "No."}[.plug]) \(.plug_note)\n\n" +
    "**State**\n" +
    (if .proven == true then "Proven on a GitHub-hosted runner: " + ([.proof[] | "[`\(.kind)`](\(.url))"] | join(", "))
     elif (.prove | length) > 0 then "Not proven yet. These entries of the Prove workflow have to be green: " + ([.prove[] | "`\(.)`"] | join(", "))
     else "Not proven. \(.unproven)" end) +
    (if .limits then "\n\n**Not covered**\n\(.limits)" else "" end) +
    "\n\n**Prior art**\n\(.prior)"' <<< "$kind")"
  gh issue edit "$number" -R "$repo" --body "$body" > /dev/null
  if [ "$(jq -r .proven <<< "$kind")" = true ]; then
    gh issue close "$number" -R "$repo" > /dev/null 2>&1 || true
  else
    gh issue reopen "$number" -R "$repo" > /dev/null 2>&1 || true
  fi
  echo "#$number $(jq -r 'if .proven == true then "proven" else "open" end' <<< "$kind")"
done
