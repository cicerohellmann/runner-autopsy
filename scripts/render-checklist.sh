#!/usr/bin/env bash
# Renders COVERAGE.md from issues/crash-kinds.json, the single list of what this project has to catch. Needs jq.
# Boxes are ticked by scripts/record-proof.sh from the result of a Prove run, never by hand.
set -euo pipefail
cd "$(dirname "$0")/.."
{
  echo "# Coverage checklist"
  echo
  echo "Every kind of failure this project has to catch. A box is ticked only when the Prove workflow forced that failure on a GitHub-hosted runner and found the expected files in the artifact. Each ticked box links to the jobs that proved it."
  echo
  echo "Generated from \`issues/crash-kinds.json\` by \`scripts/render-checklist.sh\`. Edit the JSON, not this file."
  echo
  jq -r '"**\([.[]|select(.proven==true)]|length) of \(length) proven.**\n"' issues/crash-kinds.json
  for group in test-jvm:"The test JVM dies" other-process:"Another process dies" machine:"The machine or the job fails" cross-cutting:"Across all kinds"; do
    echo "## ${group#*:}"
    echo
    jq -r --arg g "${group%%:*}" '.[] | select(.group==$g) |
      "- [\(if .proven==true then "x" else " " end)] **\(.title)** ([#\(.issue)](https://github.com/cicerohellmann/runner-autopsy/issues/\(.issue)))\n" +
      "  - Shows up as: \(.shows)\n" +
      "  - Artifact contains: \(.capture)\n" +
      (if .proven==true then "  - Proven by: " + ([.proof[] | "[`\(.kind)`](\(.url))"] | join(", "))
       elif (.prove|length) > 0 then "  - Not proven yet: " + ([.prove[] | "`\(.)`"] | join(", ")) + " must be green"
       else "  - Not proven: \(.unproven)" end) +
      (if .limits then "\n  - Not covered: \(.limits)" else "" end)' issues/crash-kinds.json
    echo
  done
} > COVERAGE.md
echo "wrote COVERAGE.md"

# PLUG-AND-PLAY.md: the same list, sorted by how much the host repository has to do.
{
  echo "# What is plug and play"
  echo
  echo "Plug and play means: add \`setup\` before and \`collect\` after the steps that can crash, and change nothing else in the repository. On a GitHub-hosted Linux runner with \`sudo\`, outside container jobs."
  echo
  echo "See [COVERAGE.md](COVERAGE.md) for what has been proven on a real runner, with links to the runs."
  echo
  echo "Generated from \`issues/crash-kinds.json\` by \`scripts/render-checklist.sh\`."
  echo
  jq -r '"| Plug and play | With one setting | Not plug and play |\n|---|---|---|\n| \([.[]|select(.plug=="yes")]|length) | \([.[]|select(.plug=="setting")]|length) | \([.[]|select(.plug=="no")]|length) |\n"' issues/crash-kinds.json
  for level in yes:"Plug and play: the two lines are enough" setting:"Plug and play with one setting" no:"Not plug and play"; do
    echo "## ${level#*:}"
    echo
    echo "| Kind of failure | How |"
    echo "|---|---|"
    jq -r --arg l "${level%%:*}" '.[] | select(.plug==$l) | "| \(.title) | \(.plug_note) |"' issues/crash-kinds.json
    echo
  done
} > PLUG-AND-PLAY.md
echo "wrote PLUG-AND-PLAY.md"
