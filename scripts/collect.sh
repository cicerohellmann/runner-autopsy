#!/usr/bin/env bash
# Collects the evidence of a failure into $OUT, flat, and only what describes a failure.
# Files of the workspace are named <module>__<file>. Runs with errors ignored: a missing piece must not hide the rest.
ROOT="${RUNNER_AUTOPSY_DIR:-/tmp/runner-autopsy}"
OUT="${OUT:?OUT is not set}"
mkdir -p "$OUT"
cd "${GITHUB_WORKSPACE:-.}" || exit 0

# Only files written since the previous collection (or since setup) belong to this failure.
marker="$ROOT/.collected"
[ -f "$marker" ] || marker="$ROOT/.since"
newer=()
if [ -f "$marker" ]; then newer=(-newer "$marker"); fi

prefix() { # <file>: the <module>__ prefix for a file of that module
  local module
  case "$1" in
    */build/*) module="${1%%/build/*}" ;;
    */target/*) module="${1%%/target/*}" ;;
    *) module="$(dirname "$1")" ;;
  esac
  module="${module#./}"
  if [ "$module" = . ]; then module=root; fi
  printf '%s__' "$(printf %s "$module" | tr / -)"
}
flat() { # <file>: copy into the artifact root as <module>__<file name>
  cp "$1" "$OUT/$(prefix "$1")$(basename "$1")"
}
processes() { # biggest processes, with the role of each build JVM instead of its endless command line
  ps -e -ww -o pid,ppid,rss,vsz,pcpu,etime,args --sort=-rss | head -n "$1" | awk '
    NR==1 {print "    PID    PPID  RSS(kB)   VSZ(kB)  %CPU    ELAPSED WHAT"; next}
    {
      n=split($7,a,"/"); what=a[n]
      if (match($0,/Gradle Test Executor [0-9]+|Gradle Worker Daemon [0-9]+|GradleDaemon|GradleWrapperMain|KotlinCompileDaemon|surefire[a-z]*[0-9_]*\.jar/)) what=substr($0,RSTART,RLENGTH)
      printf "%7s %7s %8s %9s %5s %10s %s\n",$1,$2,$3,$4,$5,$6,what
    }'
}

runner_state() {
  {
    echo "## runner"; echo "name=$RUNNER_NAME os=$RUNNER_OS arch=$RUNNER_ARCH image=$ImageOS $ImageVersion"
    uname -a; grep PRETTY_NAME /etc/os-release; uptime
    echo "## glibc"; getconf GNU_LIBC_VERSION
    echo "## java"; if command -v java >/dev/null; then java -version; fi; echo "JAVA_HOME=$JAVA_HOME"; echo "JAVA_TOOL_OPTIONS=$JAVA_TOOL_OPTIONS"
    echo "## cpu"; nproc; lscpu | grep -E 'Model name|Vendor|Hypervisor'
    echo "## free -m"; free -m
    echo "## memory pressure"; cat /proc/pressure/memory
    echo "## memory settings"; sysctl vm.overcommit_memory vm.overcommit_ratio vm.max_map_count vm.swappiness kernel.pid_max kernel.threads-max
    cat /sys/kernel/mm/transparent_hugepage/enabled
    echo "## df -h"; df -h
    echo "## df -i"; df -i /
    echo "## open files (system wide: used, free, max)"; cat /proc/sys/fs/file-nr
    echo "## threads (system wide)"; ps -eL --no-headers | wc -l
    echo "## ulimit -a"; ulimit -a
    echo "## core dumps"; cat /proc/sys/kernel/core_pattern; ls -la "$ROOT/cores"
    echo "## processes by memory"; processes 25
  } > "$OUT/runner-info.txt" 2>&1
  # Kernel log: segfault, OOM-killer and core dump lines show up here.
  (sudo -n dmesg -T || dmesg) > "$OUT/runner-dmesg.txt" 2>&1
  # System log: kills by a userspace OOM daemon and service failures, which the kernel log does not have.
  (sudo -n journalctl --no-pager -p notice --since '-3h' || journalctl --no-pager -p notice --since '-3h') 2>&1 \
    | tail -n 3000 > "$OUT/runner-journal.txt"
  [ -f "$ROOT/runner-monitor.log" ] && cp "$ROOT/runner-monitor.log" "$OUT/runner-monitor.log"
}

jvm_crash_logs() {
  # Written to the folder set up by JAVA_TOOL_OPTIONS, or to the working directory of a JVM that overrides it.
  find . \( -path ./.git -o -path ./.gradle -o -name node_modules \) -prune -o \
    \( -name 'hs_err_pid*.log' -o -name 'replay_pid*.log' \) -type f "${newer[@]}" -print \
    | while IFS= read -r f; do flat "$f"; done
  find "$ROOT/jvm" /tmp "$HOME/.gradle/daemon" "$HOME/.gradle/workers" "$HOME/.kotlin" -maxdepth 3 -type f \
    \( -name 'hs_err_pid*.log' -o -name 'replay_pid*.log' \) "${newer[@]}" 2>/dev/null \
    | sort -u | while IFS= read -r f; do cp "$f" "$OUT/$(basename "$f")"; done
  # Heap dumps exist only when setup ran with heap-dumps: true.
  find "$ROOT/jvm" -maxdepth 1 -name '*.hprof' -type f "${newer[@]}" 2>/dev/null \
    | while IFS= read -r f; do gzip -c "$f" > "$OUT/$(basename "$f").gz"; rm -f "$f"; done
}

core_dumps() {
  # Cores are too large to upload by default, so the stacks are read from them here.
  local info core pid exe
  for info in "$ROOT"/cores/core.*.info; do
    [ -f "$info" ] || continue
    core="${info%.info}"
    pid="${core##*/core.}"
    exe="$(sed -n 's/^exe=//p' "$info")"
    cp "$info" "$OUT/core-info-pid$pid.txt"
    if [ -f "$core" ]; then
      command -v gdb >/dev/null || sudo -n apt-get install -y -q gdb >/dev/null 2>&1 \
        || { sudo -n apt-get update -q >/dev/null 2>&1; sudo -n apt-get install -y -q gdb >/dev/null 2>&1; }
      {
        echo "## core of $exe (pid $pid), $(du -h "$core" | cut -f1)"
        timeout 300 gdb -batch -ex 'echo \n## signal\n' -ex 'p $_siginfo' -ex 'echo \n## crashing thread\n' -ex 'bt' \
          -ex 'echo \n## registers\n' -ex 'info registers' -ex 'echo \n## libraries\n' -ex 'info sharedlibrary' \
          -ex 'echo \n## all threads\n' -ex 'thread apply all bt' "$exe" "$core"
      } > "$OUT/native-backtrace-pid$pid.txt" 2>&1
      # jhsdb cannot read every core, so its output is kept only if it worked.
      if [ "$(basename "$exe")" = java ] && [ -x "$(dirname "$exe")/jhsdb" ]; then
        if ! timeout 300 "$(dirname "$exe")/jhsdb" jstack --exe "$exe" --core "$core" > "$OUT/java-stacks-pid$pid.txt" 2>&1 \
          || grep -q 'Error attaching' "$OUT/java-stacks-pid$pid.txt"; then
          rm -f "$OUT/java-stacks-pid$pid.txt"
        fi
      fi
      if [ "$KEEP_CORES" = true ]; then gzip -c "$core" > "$OUT/core-pid$pid.gz"; fi
    fi
    sudo -n rm -f "$core" "$info" 2>/dev/null || rm -f "$core" "$info"
  done
}

test_evidence() {
  # JUnit XML reports of Gradle and Maven, only those with a failure or error.
  find . \( -path ./.git -o -name node_modules \) -prune -o -type f -name '*.xml' \
    \( -path '*/test-results/*' -o -path '*/surefire-reports/*' -o -path '*/failsafe-reports/*' \) "${newer[@]}" -print0 \
    | xargs -0 -r grep -lE '<(failure|error)[ />]' \
    | while IFS= read -r f; do flat "$f"; done
  # Test tasks whose JVM died or whose build was killed (see the Gradle init script). Such a task either never
  # reported its end, or did not succeed and has a last test that Gradle closed as SKIPPED: that is how Gradle
  # reports the test that was running when its JVM died. The last started test is the one that was running.
  find "$ROOT/tests" -name '*.log' -type f "${newer[@]}" 2>/dev/null | sort | while IFS= read -r f; do
    if grep -qE '^[0-9:]+ done ' "$f"; then
      grep -qE '^[0-9:]+ done SUCCESS' "$f" && continue
      grep -E '^[0-9:]+ finished ' "$f" | tail -n 1 | grep -q ' | SKIPPED$' || continue
    fi
    {
      echo "## $(basename "$f" .log) (the last started test was running, or the one after it if the JVM died within a moment)"
      tail -n 8 "$f"
      echo
    } >> "$OUT/tests-running-at-crash.txt"
  done
  # Paparazzi: only the delta images (expected | diff | actual).
  find . -path '*/build/paparazzi/failures/*' -name 'delta-*.png' -type f "${newer[@]}" -print 2>/dev/null \
    | while IFS= read -r f; do flat "$f"; done
  # Thread dumps of the hang watchdog.
  find "$ROOT/threads" -name '*.txt' -type f "${newer[@]}" 2>/dev/null \
    | while IFS= read -r f; do cp "$f" "$OUT/$(basename "$f")"; done
}

build_tool_logs() {
  # The end of the Gradle and Kotlin daemon logs says why a daemon went away.
  find "$HOME/.gradle/daemon" -name 'daemon-*.out.log' -type f "${newer[@]}" 2>/dev/null \
    | while IFS= read -r f; do tail -n 300 "$f" > "$OUT/gradle-$(basename "$f" .out.log).log"; done
  find /tmp -maxdepth 1 -name 'kotlin-daemon.*.log' -type f "${newer[@]}" 2>/dev/null \
    | while IFS= read -r f; do tail -n 300 "$f" > "$OUT/$(basename "$f")"; done
  # Console output of the failed step, and the lines of it that usually name the problem.
  if [ -n "$LOG" ] && [ -f "$LOG" ]; then
    cp "$LOG" "$OUT/console-output.log"
    grep -nE "What went wrong|Execution failed for task|non-zero exit value|malloc|free\(\)|corrupted|double free|SIG[A-Z]+|A fatal error|hs_err|OutOfMemoryError|Killed|disappeared unexpectedly|core dumped|No space left|Too many open files|> Task .* FAILED|BUILD FAILURE" \
      "$LOG" | cut -c1-400 > "$OUT/summary.txt"
  fi
}

runner_state
jvm_crash_logs
core_dumps
test_evidence
build_tool_logs
touch "$ROOT/.collected" 2>/dev/null
echo "collected into $OUT:"
ls -la "$OUT"
exit 0
