# Coverage checklist

Every kind of failure this project has to catch. A box is ticked only when the Prove workflow forced that failure on a GitHub-hosted runner and found the expected files in the artifact. Each ticked box links to the jobs that proved it.

Generated from `issues/crash-kinds.json` by `scripts/render-checklist.sh`. Edit the JSON, not this file.

**21 of 26 proven.**

## The test JVM dies

- [x] **Native abort (glibc heap corruption, abort() in native code)** ([#1](https://github.com/cicerohellmann/runner-autopsy/issues/1))
  - Shows up as: Exit 134, SIGABRT. The JVM writes no hs_err log.
  - Artifact contains: Backtrace read from the core dump, core info, the test that was running.
  - Proven by: [`abort`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463979)
- [x] **Invalid memory access (SIGSEGV, SIGBUS)** ([#2](https://github.com/cicerohellmann/runner-autopsy/issues/2))
  - Shows up as: Exit 134 after the JVM handled the signal.
  - Artifact contains: hs_err log, backtrace from the core, the test that was running.
  - Proven by: [`segv`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463984)
- [x] **Illegal instruction or arithmetic fault (SIGILL, SIGFPE)** ([#3](https://github.com/cicerohellmann/runner-autopsy/issues/3))
  - Shows up as: Exit 134 after the JVM handled the signal.
  - Artifact contains: hs_err log, backtrace from the core.
  - Proven by: [`sigill`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464020), [`sigfpe`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464031)
- [x] **Internal JVM error (HotSpot assertion, GC failure)** ([#4](https://github.com/cicerohellmann/runner-autopsy/issues/4))
  - Shows up as: Exit 134.
  - Artifact contains: hs_err log.
  - Proven by: [`internal`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464322)
  - Not covered: A failure inside the garbage collector is not forced; it takes the same path as the forced internal error.
- [ ] **Crash inside the JIT compiler** ([#5](https://github.com/cicerohellmann/runner-autopsy/issues/5))
  - Shows up as: Exit 134.
  - Artifact contains: hs_err and replay logs.
  - Not proven: Cannot be forced on demand: no JVM setting makes the compiler thread crash, and a signal sent from outside lands on another thread. The crash and replay logs take the same path as the internal JVM error, which is proven.
- [x] **Native stack overflow** ([#6](https://github.com/cicerohellmann/runner-autopsy/issues/6))
  - Shows up as: Usually SIGSEGV.
  - Artifact contains: Backtrace read from the core dump, the test that was running. The JVM writes no hs_err log: its signal handler has no stack left.
  - Proven by: [`native-stack`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464055)
- [x] **Native memory exhausted (malloc or mmap fails)** ([#7](https://github.com/cicerohellmann/runner-autopsy/issues/7))
  - Shows up as: The JVM aborts with an insufficient memory message.
  - Artifact contains: hs_err log, memory of the runner over time.
  - Proven by: [`native-oom`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464150)
  - Not covered: Forced with a limit on native allocations inside the JVM. A failing mmap of the whole machine is not forced.
- [x] **Java heap exhausted** ([#8](https://github.com/cicerohellmann/runner-autopsy/issues/8))
  - Shows up as: OutOfMemoryError, reported as an ordinary failed test.
  - Artifact contains: The test that was running, and the end of the Gradle daemon log, which names the error; a compressed heap dump when heap-dumps is on. There is no test report when the test process can no longer write one.
  - Proven by: [`heap-oom`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464133)
- [x] **Metaspace or thread limit exhausted** ([#9](https://github.com/cicerohellmann/runner-autopsy/issues/9))
  - Shows up as: OutOfMemoryError variants.
  - Artifact contains: The test that was running, and the end of the Gradle daemon log, which names the error. There is no test report: the test process can no longer write one.
  - Proven by: [`metaspace-oom`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464043)
  - Not covered: The thread limit is not forced.
- [x] **Killed by the kernel for memory (OOM killer)** ([#10](https://github.com/cicerohellmann/runner-autopsy/issues/10))
  - Shows up as: Exit 137, SIGKILL. Nothing is written by the process.
  - Artifact contains: Kernel log, memory of the runner over time, the test that was running.
  - Proven by: [`oom-kill`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464201), [`kill`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463988)
  - Not covered: The kernel kill is forced on a small process inside a memory-limited scope, so that the runner survives. For a JVM, only the kill signal is forced, not the memory shortage.
- [ ] **Killed by a userspace out-of-memory daemon** ([#11](https://github.com/cicerohellmann/runner-autopsy/issues/11))
  - Shows up as: Exit 137 or 143.
  - Artifact contains: System journal.
  - Not proven: Cannot be forced on a GitHub-hosted runner: neither systemd-oomd nor earlyoom is running there (checked in the Prove workflow, step "Runner facts"). The system journal is collected, which is where such a kill would be logged.
- [x] **JVM exits by itself (System.exit, Runtime.halt)** ([#12](https://github.com/cicerohellmann/runner-autopsy/issues/12))
  - Shows up as: Any other exit value.
  - Artifact contains: The test that was running.
  - Proven by: [`halt`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463970), [`exit`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464080)
- [x] **Hang or deadlock** ([#13](https://github.com/cicerohellmann/runner-autopsy/issues/13))
  - Shows up as: The step or job runs into its time limit.
  - Artifact contains: Thread dumps of all JVMs taken before the limit, the test that was running.
  - Proven by: [`hang`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464087)

## Another process dies

- [x] **Gradle daemon crashes or disappears** ([#14](https://github.com/cicerohellmann/runner-autopsy/issues/14))
  - Shows up as: Gradle build daemon disappeared unexpectedly.
  - Artifact contains: hs_err log of the daemon, end of the daemon log.
  - Proven by: [`gradle-daemon`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925466109)
- [x] **Kotlin compile daemon crashes** ([#15](https://github.com/cicerohellmann/runner-autopsy/issues/15))
  - Shows up as: Compilation fails or falls back to in-process.
  - Artifact contains: hs_err log, end of the daemon log.
  - Proven by: [`kotlin-daemon`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925466390)
- [x] **Gradle worker crashes (lint, KSP, other tooling)** ([#16](https://github.com/cicerohellmann/runner-autopsy/issues/16))
  - Shows up as: Worker process finished with a non-zero exit value.
  - Artifact contains: hs_err log and core backtrace of the worker.
  - Proven by: [`gradle-worker`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925466440)
- [x] **Non-Java tool crashes** ([#17](https://github.com/cicerohellmann/runner-autopsy/issues/17))
  - Shows up as: A native program dies with a signal.
  - Artifact contains: Backtrace read from its core dump, core info.
  - Proven by: [`native-tool`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464056)

## The machine or the job fails

- [x] **Disk full** ([#18](https://github.com/cicerohellmann/runner-autopsy/issues/18))
  - Shows up as: No space left on device.
  - Artifact contains: Disk usage over time and at the failure.
  - Proven by: [`disk-full`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463958)
  - Not covered: Forced on a small extra file system. Filling the disk of the runner itself is not forced, because the collection then has nowhere to write.
- [x] **Out of file handles, processes or threads** ([#19](https://github.com/cicerohellmann/runner-autopsy/issues/19))
  - Shows up as: Too many open files, unable to create native thread.
  - Artifact contains: Limits and system-wide counts at the failure.
  - Proven by: [`fd-exhausted`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464116)
  - Not covered: Forced for file handles of one process. Process and thread limits are not forced.
- [x] **Job hits its time limit or is cancelled** ([#20](https://github.com/cicerohellmann/runner-autopsy/issues/20))
  - Shows up as: The job is cancelled; later steps may not run.
  - Artifact contains: Thread dumps from the watchdog and the test that was running.
  - Proven by: [`time-limit`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505398/job/139929591381)
  - Not covered: Proven for the time limit of a job. A cancellation by a user is not forced.
- [ ] **Runner lost (VM shut down, agent dies, network drops)** ([#21](https://github.com/cicerohellmann/runner-autopsy/issues/21))
  - Shows up as: The runner has received a shutdown signal, or lost communication with the server.
  - Artifact contains: Nothing today: no step can upload. Evidence has to leave the machine while the job runs.
  - Not proven: Cannot be forced without losing the proof with it, and cannot be plug and play: no step runs after the runner is gone, so evidence would have to be sent to storage during the job, which needs a destination and credentials.
- [x] **Network or dependency download failure** ([#22](https://github.com/cicerohellmann/runner-autopsy/issues/22))
  - Shows up as: Build fails while resolving or downloading.
  - Artifact contains: End of the Gradle daemon log, which names the download that failed.
  - Proven by: [`download-failure`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925466382)
  - Not covered: Gradle only. For other tools the evidence is in the console output of the failed step.

## Across all kinds

- [x] **Which test was running when the JVM died** ([#23](https://github.com/cicerohellmann/runner-autopsy/issues/23))
  - Shows up as: Gradle reports the test of a dead JVM as finished.
  - Artifact contains: tests-running-at-crash.txt from the Gradle init script. Maven and other build tools are not covered.
  - Proven by: [`abort`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463979), [`segv`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463984), [`kill`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463988), [`halt`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463970), [`exit`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464080), [`hang`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925464087)
  - Not covered: Gradle only. A JVM that dies within a moment of a test starting is blamed on the test before it, because Gradle learns about a started test with a small delay.
- [ ] **Recognise the same crash across runs** ([#24](https://github.com/cicerohellmann/runner-autopsy/issues/24))
  - Shows up as: Each artifact stands alone.
  - Artifact contains: A stable signature per crash, so recurring crashes can be counted.
  - Not proven: Not implemented, and cannot be plug and play: it needs somewhere to remember earlier crashes between runs.
- [ ] **Console output of the failed step without changing the step** ([#25](https://github.com/cicerohellmann/runner-autopsy/issues/25))
  - Shows up as: The collect action only gets the log if the step tees it to a file.
  - Artifact contains: console-output.log and summary.txt.
  - Not proven: Cannot be plug and play: a step cannot read the output of another step. The step has to write its output to a file and pass it as `log`, which is a change to the host workflow.
- [x] **Ordinary failing test, including flaky exceptions thrown inside a test framework** ([#26](https://github.com/cicerohellmann/runner-autopsy/issues/26))
  - Shows up as: The test task fails; the console shows only the first line of the exception.
  - Artifact contains: The JUnit report of the failing test, with the full stack trace and cause.
  - Proven by: [`fail`](https://github.com/cicerohellmann/runner-autopsy/actions/runs/45824505683/job/139925463932)

