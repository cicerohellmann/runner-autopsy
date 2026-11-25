# runner-autopsy

Crash evidence from Linux CI runners.

When a CI job crashes on a hosted Linux runner, the machine is gone before anyone can look at it.
These two GitHub Actions make the runner keep the evidence and upload it as one flat artifact.

> **Status: nothing in this repository has run on a runner yet.** The [Prove workflow](.github/workflows/prove.yml)
> forces each kind of crash and checks the artifact. Until its entries are green, treat every claim below as intended behaviour.

## Use it

```yaml
steps:
  - uses: actions/checkout@v4
  - uses: cicerohellmann/runner-autopsy/setup@main      # before the steps that can crash

  - run: ./gradlew test

  - uses: cicerohellmann/runner-autopsy/collect@main    # after them
    if: failure()
```

Nothing in the repository's build has to change. Linux runners only; on other systems `setup` prints a warning and does nothing.

To get one artifact per failing step, call `collect` after each of them with a different `name`. Each call only collects what was written since the previous one.

## What ends up in the artifact

| File | From |
|---|---|
| `native-backtrace-pid<N>.txt` | gdb backtrace of every process that dumped core: signal, crashing thread, registers, libraries, all threads |
| `core-info-pid<N>.txt` | Command line, working directory, limits and memory map of that process, read while it was dying |
| `hs_err_pid<N>.log`, `replay_pid<N>.log` | Crash logs of any JVM in the job |
| `tests-running-at-crash.txt` | Last test events of every Gradle test task that never finished |
| `<module>__TEST-*.xml` | JUnit reports that contain a failure (Gradle and Maven layouts) |
| `threads-pid<N>-round<R>.txt` | Thread dumps of all JVMs, if `hang-dump-after-minutes` is set |
| `java_pid<N>.hprof.gz` | Heap dump on `OutOfMemoryError`, if `heap-dumps` is on |
| `runner-info.txt`, `runner-monitor.log` | The machine at the failure, and its load and biggest processes every 15 seconds |
| `runner-dmesg.txt`, `runner-journal.txt` | Kernel and system log: out-of-memory kills, segfault lines |
| `gradle-daemon-*.log`, `kotlin-daemon.*.log` | End of the build daemon logs |
| `console-output.log`, `summary.txt` | Output of the failed step, if it was written to a file and passed as `log` |

## Inputs

`setup`

| Input | Default | |
|---|---|---|
| `heap-dumps` | `false` | Heap dump on `OutOfMemoryError`. Large, and can contain secrets. |
| `hang-dump-after-minutes` | empty | Take thread dumps after this many minutes. Set it a few minutes below the job's time limit. |
| `monitor-interval` | `15` | Seconds between runner samples. |

`collect`

| Input | Default | |
|---|---|---|
| `name` | `job` | Part of the artifact name. Must be unique within the run. |
| `log` | empty | File with the console output of the failed step. |
| `keep-cores` | `false` | Upload compressed core dumps. Large, and can contain secrets. |
| `retention-days` | `7` | |

## How it works

- **Core dumps** go through a kernel pipe handler, so no step has to run `ulimit -c unlimited`. Needs `sudo`; does not work inside container jobs.
- **JVM crash logs** are redirected with `JAVA_TOOL_OPTIONS`, which every JVM of the later steps inherits. Each JVM prints a `Picked up JAVA_TOOL_OPTIONS` line.
- **Running tests** are logged by a Gradle init script placed in the Gradle user home.
- **Runner monitor and hang watchdog** are background processes started by `setup`.

## What it does not catch yet

[PLUG-AND-PLAY.md](PLUG-AND-PLAY.md) lists what works with the two lines alone, what needs a setting and what cannot work this way. [COVERAGE.md](COVERAGE.md) is the checklist of every kind of failure, with a box that is ticked once the Prove workflow has shown it is caught. Each entry also has an issue. Known holes: a runner that disappears, jobs killed at their time limit without `hang-dump-after-minutes`, and build tools other than Gradle for the running test.

## Prove a kind of crash

Add an entry to the matrix in [prove.yml](.github/workflows/prove.yml): a way to force the crash and the files the artifact must contain. The entry is red until the collection works.
