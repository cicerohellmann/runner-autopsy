#!/usr/bin/env bash
# Prepares the runner. Never fails the job: every part that cannot be set up only prints a warning.
ROOT=/tmp/runner-autopsy
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ "$(uname -s)" != Linux ]; then
  echo "::warning::runner-autopsy supports Linux runners only; nothing was set up"
  exit 0
fi

mkdir -p "$ROOT"/{cores,jvm,tests,threads}
chmod 1777 "$ROOT" "$ROOT"/* 2>/dev/null

# Core dumps go through a handler instead of a file pattern: piped cores ignore `ulimit -c`,
# so no step has to raise it, and the handler can still read /proc of the dying process.
if sudo -n true 2>/dev/null \
  && sudo install -m 0755 "$HERE/core-handler.sh" /usr/local/bin/runner-autopsy-core-handler \
  && sudo sysctl -q -w kernel.core_pipe_limit=16 \
  && sudo sysctl -q -w "kernel.core_pattern=|/usr/local/bin/runner-autopsy-core-handler %P %s %t %E"; then
  echo "core dumps: $(cat /proc/sys/kernel/core_pattern)"
else
  echo "::warning::runner-autopsy could not enable core dumps (needs sudo and a runner that is not a container)"
fi

# Crash logs of every JVM started by later steps go to one folder.
jvm="-XX:ErrorFile=$ROOT/jvm/hs_err_pid%p.log -XX:ReplayDataFile=$ROOT/jvm/replay_pid%p.log"
if [ "$HEAP_DUMPS" = true ]; then
  jvm="$jvm -XX:+HeapDumpOnOutOfMemoryError -XX:HeapDumpPath=$ROOT/jvm"
fi
if [ -n "$GITHUB_ENV" ]; then
  echo "JAVA_TOOL_OPTIONS=${JAVA_TOOL_OPTIONS:+$JAVA_TOOL_OPTIONS }$jvm" >> "$GITHUB_ENV"
  echo "RUNNER_AUTOPSY_DIR=$ROOT" >> "$GITHUB_ENV"
fi

# Gradle picks init scripts up from its user home, so the build of the repository stays untouched.
init="${GRADLE_USER_HOME:-$HOME/.gradle}/init.d"
mkdir -p "$init" && cp "$HERE/../gradle/runner-autopsy.init.gradle" "$init/" \
  || echo "::warning::runner-autopsy could not install its Gradle init script"

nohup bash "$HERE/runner-monitor.sh" "${MONITOR_INTERVAL:-15}" > "$ROOT/runner-monitor.log" 2>&1 &
disown
if [[ "$HANG_MINUTES" =~ ^[0-9]+$ ]]; then
  nohup bash "$HERE/hang-watchdog.sh" "$HANG_MINUTES" > "$ROOT/threads/watchdog.log" 2>&1 &
  disown
fi

touch "$ROOT/.since"
exit 0
