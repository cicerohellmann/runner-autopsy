#!/usr/bin/env bash
# Samples the load of the runner and its biggest processes, so that a crash can be put next to
# what the machine was doing at that moment. Argument: seconds between two samples.
interval="${1:-15}"
while true; do
  echo "=== $(date -u +%FT%TZ) load: $(cut -d' ' -f1-4 /proc/loadavg) | memory pressure: $(head -n1 /proc/pressure/memory 2>/dev/null)"
  free -m | sed -n 2,3p
  df -h / | sed -n 2p
  ps -e -ww -o pid,ppid,rss,pcpu,etime,args --sort=-rss | head -n 9 | awk '
    NR==1 {print "    PID    PPID  RSS(kB)  %CPU    ELAPSED WHAT"; next}
    {
      n=split($6,a,"/"); what=a[n]
      if (match($0,/Gradle Test Executor [0-9]+|Gradle Worker Daemon [0-9]+|GradleDaemon|GradleWrapperMain|KotlinCompileDaemon|surefire[a-z]*[0-9_]*\.jar/)) what=substr($0,RSTART,RLENGTH)
      printf "%7s %7s %8s %5s %10s %s\n",$1,$2,$3,$4,$5,what
    }'
  sleep "$interval"
done
