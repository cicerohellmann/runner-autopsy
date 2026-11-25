#!/usr/bin/env bash
# Creates one GitHub issue per kind of crash from issues/crash-kinds.json. Needs gh and jq.
# Usage: scripts/create-issues.sh <owner>/<repo>
set -euo pipefail
repo="${1:?usage: create-issues.sh <owner>/<repo>}"
file="$(dirname "$0")/../issues/crash-kinds.json"

list="$(mktemp)"

for label in test-jvm other-process machine cross-cutting; do
  gh label create "$label" -R "$repo" --force > /dev/null
done

jq -c '.[]' "$file" | while IFS= read -r kind; do
  title="$(jq -r .title <<< "$kind")"
  prove="$(jq -r .prove <<< "$kind")"
  if [ -n "$prove" ]; then
    proof="The \`$prove\` entry of the Prove workflow is green."
  else
    proof="Not forced yet. Add an entry to the Prove workflow that forces it, and make it green."
  fi
  url="$(gh issue create -R "$repo" --title "$title" --label "$(jq -r .group <<< "$kind")" --body "$(cat <<BODY
**How it shows up**
$(jq -r .shows <<< "$kind")

**What the artifact should contain**
$(jq -r .capture <<< "$kind")

**Done when**
$proof

**Prior art**
$(jq -r .prior <<< "$kind")
BODY
)")"
  echo "- [ ] #${url##*/}" >> "$list"
  echo "$url"
done

# One issue that lists all of them: GitHub shows its progress as the others are closed.
gh issue create -R "$repo" --title "Coverage checklist" --body "$(cat "$list")"
