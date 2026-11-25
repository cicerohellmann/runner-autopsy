#!/usr/bin/env bash
# Takes thread dumps of all running JVMs once the job has been running suspiciously long.
# A job that hits its time limit is killed without a trace, so the dumps have to exist before that.
# Argument: minutes to wait. Two rounds are taken a minute apart: threads that did not move are the stuck ones.
dir=/tmp/runner-autopsy/threads
sleep "$(( $1 * 60 ))"
for round in 1 2; do
  ps -e -ww -o pid,ppid,etime,stat,args --forest > "$dir/processes-round$round.txt" 2>&1
  for pid in $(pgrep -x java); do
    jcmd="$(dirname "$(readlink "/proc/$pid/exe")")/jcmd"
    [ -x "$jcmd" ] || continue
    timeout 30 "$jcmd" "$pid" Thread.print -l > "$dir/threads-pid$pid-round$round.txt" 2>&1
  done
  echo "$(date -u +%FT%TZ) round $round done"
  sleep 60
done
