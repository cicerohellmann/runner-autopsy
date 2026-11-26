# runner-autopsy

Crash evidence from Linux CI runners.

When a CI job crashes on a hosted Linux runner, the machine is gone before anyone can look at it.
These two GitHub Actions make the runner keep the evidence and upload it as one flat artifact.

> **Status:** 21 of the 26 kinds of failure in [COVERAGE.md](COVERAGE.md) are proven: the [Prove workflow](.github/workflows/prove.yml)
> forced each of them on a GitHub-hosted `ubuntu-24.04` runner and found the evidence in the artifact
> ([the run](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683)). The other five are listed with the reason they are not.
> Proven with Temurin 21 and Gradle; other runners, JDKs and build tools have not been tried.

## Use it

```yaml
steps:
  - uses: actions/checkout@v4
  - uses: cicerohellmann/runner-autopsy/setup@v1      # before the steps that can crash

  - run: ./gradlew test

  - uses: cicerohellmann/runner-autopsy/collect@v1    # after them
    if: failure()
```

Nothing in the repository's build has to change. The [Sample workflow](.github/workflows/sample.yml) is exactly this, with a crash in the middle
([a run](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505437)).

Use `if: always()` instead of `if: failure()` if the job can run into its time limit: `collect` then still runs and uploads.

 Linux runners only; on other systems `setup` prints a warning and does nothing.

To get one artifact per failing step, call `collect` after each of them with a different `name`. Each call only collects what was written since the previous one.

## What you get for each kind of failure

<!-- outcomes:start -->
| Kind of failure | What the artifact gives you | Proven |
|---|---|---|
| Native abort (glibc heap corruption, abort() in native code) | Backtrace read from the core dump, core info, the test that was running. | [`abort`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463979) |
| Invalid memory access (SIGSEGV, SIGBUS) | hs_err log, backtrace from the core, the test that was running. | [`segv`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463984) |
| Illegal instruction or arithmetic fault (SIGILL, SIGFPE) | hs_err log, backtrace from the core. | [`sigill`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464020) [`sigfpe`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464031) |
| Internal JVM error (HotSpot assertion, GC failure) | hs_err log. | [`internal`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464322) |
| Crash inside the JIT compiler | hs_err and replay logs. | no ([#5](https://github.com/cicerohellmann/runner-autopsy/issues/5)) |
| Native stack overflow | Backtrace read from the core dump, the test that was running. The JVM writes no hs_err log: its signal handler has no stack left. | [`native-stack`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464055) |
| Native memory exhausted (malloc or mmap fails) | hs_err log, memory of the runner over time. | [`native-oom`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464150) |
| Java heap exhausted | The test that was running, and the end of the Gradle daemon log, which names the error; a compressed heap dump when heap-dumps is on. There is no test report when the test process can no longer write one. | [`heap-oom`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464133) |
| Metaspace or thread limit exhausted | The test that was running, and the end of the Gradle daemon log, which names the error. There is no test report: the test process can no longer write one. | [`metaspace-oom`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464043) |
| Killed by the kernel for memory (OOM killer) | Kernel log, memory of the runner over time, the test that was running. | [`oom-kill`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464201) [`kill`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463988) |
| Killed by a userspace out-of-memory daemon | System journal. | no ([#11](https://github.com/cicerohellmann/runner-autopsy/issues/11)) |
| JVM exits by itself (System.exit, Runtime.halt) | The test that was running. | [`halt`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463970) [`exit`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464080) |
| Hang or deadlock | Thread dumps of all JVMs taken before the limit, the test that was running. | [`hang`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464087) |
| Gradle daemon crashes or disappears | hs_err log of the daemon, end of the daemon log. | [`gradle-daemon`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925466109) |
| Kotlin compile daemon crashes | hs_err log, end of the daemon log. | [`kotlin-daemon`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925466390) |
| Gradle worker crashes (lint, KSP, other tooling) | hs_err log and core backtrace of the worker. | [`gradle-worker`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925466440) |
| Non-Java tool crashes | Backtrace read from its core dump, core info. | [`native-tool`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464056) |
| Disk full | Disk usage over time and at the failure. | [`disk-full`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463958) |
| Out of file handles, processes or threads | Limits and system-wide counts at the failure. | [`fd-exhausted`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464116) |
| Job hits its time limit or is cancelled | Thread dumps from the watchdog and the test that was running. | [`time-limit`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505398/job/139929591381) |
| Runner lost (VM shut down, agent dies, network drops) | Nothing today: no step can upload. Evidence has to leave the machine while the job runs. | no ([#21](https://github.com/cicerohellmann/runner-autopsy/issues/21)) |
| Network or dependency download failure | End of the Gradle daemon log, which names the download that failed. | [`download-failure`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925466382) |
| Which test was running when the JVM died | tests-running-at-crash.txt from the Gradle init script. Maven and other build tools are not covered. | [`abort`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463979) [`segv`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463984) [`kill`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463988) [`halt`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463970) [`exit`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464080) [`hang`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464087) |
| Recognise the same crash across runs | A stable signature per crash, so recurring crashes can be counted. | no ([#24](https://github.com/cicerohellmann/runner-autopsy/issues/24)) |
| Console output of the failed step without changing the step | console-output.log and summary.txt. | no ([#25](https://github.com/cicerohellmann/runner-autopsy/issues/25)) |
| Ordinary failing test, including flaky exceptions thrown inside a test framework | The JUnit report of the failing test, with the full stack trace and cause. | [`fail`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463932) |
<!-- outcomes:end -->

## What ends up in the artifact

| File | From |
|---|---|
| `native-backtrace-pid<N>.txt` | gdb backtrace of every process that dumped core: signal, crashing thread, registers, libraries, all threads |
| `core-info-pid<N>.txt` | Command line, working directory, limits and memory map of that process, read while it was dying |
| `hs_err_pid<N>.log`, `replay_pid<N>.log` | Crash logs of any JVM in the job: test JVMs, Gradle daemon and workers, Kotlin daemon |
| `tests-running-at-crash.txt` | Last test events of every Gradle test task that never finished |
| `<module>__TEST-*.xml` | JUnit reports that contain a failure (Gradle and Maven layouts) |
| `threads-pid<N>-round<R>.txt` | Thread dumps of all JVMs, if `hang-dump-after-minutes` is set |
| `java_pid<N>.hprof.gz` | Heap dump on `OutOfMemoryError`, if `heap-dumps` is on |
| `runner-info.txt`, `runner-monitor.log` | The machine at the failure, and its load and biggest processes every 15 seconds |
| `runner-dmesg.txt`, `runner-journal.txt` | Kernel and system log: out-of-memory kills, segfault lines |
| `gradle-daemon-*.log`, `kotlin-daemon.*.log` | End of the build daemon logs. Names an `OutOfMemoryError` or a failed download when there is no test report |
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
- **JVM crash logs** are redirected with `JAVA_TOOL_OPTIONS`, which every JVM of the later steps inherits. Each JVM prints a `Picked up JAVA_TOOL_OPTIONS` line. JVMs that write their crash log elsewhere, like Gradle workers, are found in the workspace and the Gradle and Kotlin folders.
- **Running tests** are logged by a Gradle init script placed in the Gradle user home.
- **Runner monitor and hang watchdog** are background processes started by `setup`.

## Limits

Found while proving it:

- **No JVM crash log for a native stack overflow.** The JVM cannot write one; the core backtrace is the evidence.
- **No test report when the heap or the metaspace runs out.** The test process can no longer write one. The running test, the daemon log and, if switched on, the heap dump are the evidence.
- **The running test can be off by one.** Gradle learns about a started test with a small delay, so a JVM that dies within a moment of a test starting is blamed on the test before it.
- **The running test is Gradle only.** Other build tools each need their own hook.
- **A self-inflicted kill leaves nothing in the kernel log.** Only a real out-of-memory kill is logged there.

Not caught: a crash inside the JIT compiler and a kill by a userspace out-of-memory daemon could not be forced, a lost runner leaves no step to upload anything, the same crash is not recognised across runs, and the console output of the failed step is only collected when the step writes it to a file and passes it as `log`. Does not work in container jobs or without `sudo`.

[COVERAGE.md](COVERAGE.md) has every kind of failure with a link to the job that proved it. [PLUG-AND-PLAY.md](PLUG-AND-PLAY.md) lists what works with the two lines alone and what needs a setting.

## Prove a kind of crash

Add an entry to the matrix in [prove.yml](.github/workflows/prove.yml): a way to force the crash and the files the artifact must contain. The entry is red until the collection works.
