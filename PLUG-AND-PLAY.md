# What is plug and play

Plug and play means: add `setup` before and `collect` after the steps that can crash, and change nothing else in the repository. On a GitHub-hosted Linux runner with `sudo`, outside container jobs.

This is the design, not a result: see [COVERAGE.md](COVERAGE.md) for what has been proven on a real runner.

Generated from `issues/crash-kinds.json` by `scripts/render-checklist.sh`.

| Plug and play | With one setting | Not plug and play |
|---|---|---|
| 19 | 3 | 4 |

## Plug and play: the two lines are enough

| Kind of failure | How |
|---|---|
| Native abort (glibc heap corruption, abort() in native code) | Core backtrace and the running test, with no settings. |
| Invalid memory access (SIGSEGV, SIGBUS) | Crash log and core backtrace, with no settings. |
| Illegal instruction or arithmetic fault (SIGILL, SIGFPE) | Same mechanism as invalid memory access. |
| Internal JVM error (HotSpot assertion, GC failure) | The JVM writes the crash log to our folder by itself. |
| Crash inside the JIT compiler | Crash and replay logs go to our folder by themselves. |
| Native stack overflow | Same mechanism as invalid memory access. |
| Native memory exhausted (malloc or mmap fails) | Crash log plus memory samples of the runner. |
| Metaspace or thread limit exhausted | Failing test report plus thread and memory counts of the runner. |
| Killed by the kernel for memory (OOM killer) | Kernel log, memory samples and the running test. The process itself leaves nothing. |
| Killed by a userspace out-of-memory daemon | Read from the system journal. |
| JVM exits by itself (System.exit, Runtime.halt) | The running test names the culprit. Gradle only. |
| Gradle daemon crashes or disappears | The daemon inherits the crash-log folder; the end of its log is collected. |
| Kotlin compile daemon crashes | Same as the Gradle daemon. |
| Gradle worker crashes (lint, KSP, other tooling) | Workers inherit the crash-log folder and the core handler. |
| Non-Java tool crashes | The core handler catches every process on the machine, not only JVMs. |
| Disk full | Disk usage is sampled over time and recorded at the failure. |
| Out of file handles, processes or threads | Limits and system-wide counts are recorded at the failure. |
| Which test was running when the JVM died | Gradle only. Other build tools each need their own hook. |
| Ordinary failing test, including flaky exceptions thrown inside a test framework | The failing test report is collected from its standard location. |

## Plug and play with one setting

| Kind of failure | How |
|---|---|
| Java heap exhausted | The failing test report needs nothing. The heap dump needs `heap-dumps: true`, because it is large and can contain secrets. |
| Hang or deadlock | Needs `hang-dump-after-minutes`, because only the user knows how long the job should take. |
| Job hits its time limit or is cancelled | Thread dumps need `hang-dump-after-minutes`, and `collect` must run with `if: always()`. Whether GitHub still runs it after a time limit is unproven. |

## Not plug and play

| Kind of failure | How |
|---|---|
| Runner lost (VM shut down, agent dies, network drops) | No step runs after the runner is gone. Evidence would have to be sent to storage during the job, which needs a destination and credentials. |
| Network or dependency download failure | The evidence is in the console output of the failed step, which another step cannot read. |
| Recognise the same crash across runs | Needs somewhere to remember earlier crashes between runs. |
| Console output of the failed step without changing the step | The step has to write its output to a file and pass it as `log`. |

