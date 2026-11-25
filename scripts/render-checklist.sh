#!/usr/bin/env bash
# Renders COVERAGE.md from issues/crash-kinds.json, the single list of what this project has to catch. Needs jq.
# Tick a box by setting "proven": true on the entry once its Prove entry is green, then run this again.
set -euo pipefail
cd "$(dirname "$0")/.."
{
  echo "# Coverage checklist"
  echo
  echo "Every kind of failure this project has to catch. A box is ticked only when the Prove workflow forces that failure on a real runner and finds the expected files in the artifact."
  echo
  echo "Generated from \`issues/crash-kinds.json\` by \`scripts/render-checklist.sh\`. Edit the JSON, not this file."
  echo
  jq -r '"**\([.[]|select(.proven==true)]|length) of \(length) proven.**\n"' issues/crash-kinds.json
  for group in test-jvm:"The test JVM dies" other-process:"Another process dies" machine:"The machine or the job fails" cross-cutting:"Across all kinds"; do
    echo "## ${group#*:}"
    echo
    jq -r --arg g "${group%%:*}" '.[] | select(.group==$g) |
      "- [\(if .proven==true then "x" else " " end)] **\(.title)**\n" +
      "  - Shows up as: \(.shows)\n" +
      "  - Artifact should contain: \(.capture)\n" +
      "  - Prove entry: \(if .prove=="" then "none yet, has to be written" else "`\(.prove)`" end)\n" +
      "  - Prior art: \(.prior)"' issues/crash-kinds.json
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
  echo "This is the design, not a result: see [COVERAGE.md](COVERAGE.md) for what has been proven on a real runner."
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
