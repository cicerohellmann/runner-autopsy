#!/bin/bash
# Run by the kernel (as root, without environment) for every process that dumps core; the core arrives on stdin.
# Arguments: <pid> <signal> <time> <path of the executable with ! for />
PATH=/usr/sbin:/usr/bin:/sbin:/bin
pid=$1
dir=/tmp/runner-autopsy/cores
max_cores=4
max_bytes=$((8 * 1024 * 1024 * 1024))

{
  echo "pid=$pid"
  echo "signal=$2"
  echo "time=$(date -u -d "@$3" +%FT%TZ 2>/dev/null)"
  echo "exe=$(printf %s "$4" | tr '!' /)"
  echo "cwd=$(readlink "/proc/$pid/cwd")"
  echo "cmdline=$(tr '\0' ' ' < "/proc/$pid/cmdline" | cut -c1-4000)"
  echo "## status"
  cat "/proc/$pid/status"
  echo "## limits"
  cat "/proc/$pid/limits"
  echo "## maps"
  cat "/proc/$pid/maps"
} > "$dir/core.$pid.info" 2>&1

# Cores are large: keep only the first few so that a crash loop cannot fill the disk.
if [ "$(find "$dir" -name 'core.*' ! -name '*.info' | wc -l)" -lt "$max_cores" ]; then
  head -c "$max_bytes" > "$dir/core.$pid"
else
  echo "core not kept: already $max_cores cores" >> "$dir/core.$pid.info"
fi
chmod 644 "$dir"/core.* 2>/dev/null
exit 0
