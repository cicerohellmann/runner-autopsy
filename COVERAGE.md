# Coverage checklist

Every kind of failure this project has to catch. A box is ticked only when the Prove workflow forces that failure on a real runner and finds the expected files in the artifact.

Generated from `issues/crash-kinds.json` by `scripts/render-checklist.sh`. Edit the JSON, not this file.

**0 of 26 proven.**

## The test JVM dies

- [ ] **Native abort (glibc heap corruption, abort() in native code)**
  - Shows up as: Exit 134, SIGABRT. The JVM writes no hs_err log.
  - Artifact should contain: Backtrace read from the core dump, core info, the test that was running.
  - Prove entry: `abort`
  - Prior art: senzing-factory/github-action-core-dumps, itamarst/gha-upload-cores
- [ ] **Invalid memory access (SIGSEGV, SIGBUS)**
  - Shows up as: Exit 134 after the JVM handled the signal.
  - Artifact should contain: hs_err log, backtrace from the core, the test that was running.
  - Prove entry: `segv`
  - Prior art: camunda/camunda pull request 67575
- [ ] **Illegal instruction or arithmetic fault (SIGILL, SIGFPE)**
  - Shows up as: Exit 134 after the JVM handled the signal.
  - Artifact should contain: hs_err log, backtrace from the core.
  - Prove entry: none yet, has to be written
  - Prior art: Same pattern as SIGSEGV
- [ ] **Internal JVM error (HotSpot assertion, GC failure)**
  - Shows up as: Exit 134.
  - Artifact should contain: hs_err log.
  - Prove entry: none yet, has to be written
  - Prior art: OpenJDK test/failure_handler (JEP 279)
- [ ] **Crash inside the JIT compiler**
  - Shows up as: Exit 134.
  - Artifact should contain: hs_err and replay logs.
  - Prove entry: none yet, has to be written
  - Prior art: None found. May not be possible to force.
- [ ] **Native stack overflow**
  - Shows up as: Usually SIGSEGV.
  - Artifact should contain: hs_err log.
  - Prove entry: none yet, has to be written
  - Prior art: Same pattern as SIGSEGV
- [ ] **Native memory exhausted (malloc or mmap fails)**
  - Shows up as: The JVM aborts with an insufficient memory message.
  - Artifact should contain: hs_err log, memory of the runner over time.
  - Prove entry: none yet, has to be written
  - Prior art: Same pattern as SIGSEGV
- [ ] **Java heap exhausted**
  - Shows up as: OutOfMemoryError, reported as an ordinary failed test.
  - Artifact should contain: Failing test result, compressed heap dump when heap-dumps is on.
  - Prove entry: `heap-oom`
  - Prior art: None found
- [ ] **Metaspace or thread limit exhausted**
  - Shows up as: OutOfMemoryError variants.
  - Artifact should contain: Failing test result, thread and memory counts of the runner.
  - Prove entry: none yet, has to be written
  - Prior art: None found
- [ ] **Killed by the kernel for memory (OOM killer)**
  - Shows up as: Exit 137, SIGKILL. Nothing is written by the process.
  - Artifact should contain: Kernel log, memory of the runner over time, the test that was running.
  - Prove entry: `kill`
  - Prior art: step-security/workflow-telemetry-action, Garbee/runner-resource-usage for the memory part
- [ ] **Killed by a userspace out-of-memory daemon**
  - Shows up as: Exit 137 or 143.
  - Artifact should contain: System journal.
  - Prove entry: none yet, has to be written
  - Prior art: None found
- [ ] **JVM exits by itself (System.exit, Runtime.halt)**
  - Shows up as: Any other exit value.
  - Artifact should contain: The test that was running.
  - Prove entry: `exit, halt`
  - Prior art: None found
- [ ] **Hang or deadlock**
  - Shows up as: The step or job runs into its time limit.
  - Artifact should contain: Thread dumps of all JVMs taken before the limit, the test that was running.
  - Prove entry: `hang`
  - Prior art: Apache Kafka CI (mumrah.substack.com/p/build-timeouts)

## Another process dies

- [ ] **Gradle daemon crashes or disappears**
  - Shows up as: Gradle build daemon disappeared unexpectedly.
  - Artifact should contain: hs_err log of the daemon, end of the daemon log.
  - Prove entry: none yet, has to be written
  - Prior art: None found
- [ ] **Kotlin compile daemon crashes**
  - Shows up as: Compilation fails or falls back to in-process.
  - Artifact should contain: hs_err log, end of the daemon log.
  - Prove entry: none yet, has to be written
  - Prior art: None found
- [ ] **Gradle worker crashes (lint, KSP, other tooling)**
  - Shows up as: Worker process finished with a non-zero exit value.
  - Artifact should contain: hs_err log or core backtrace of the worker.
  - Prove entry: none yet, has to be written
  - Prior art: None found
- [ ] **Non-Java tool crashes**
  - Shows up as: A native program dies with a signal.
  - Artifact should contain: Backtrace read from its core dump, core info.
  - Prove entry: `native-tool`
  - Prior art: senzing-factory/github-action-core-dumps

## The machine or the job fails

- [ ] **Disk full**
  - Shows up as: No space left on device.
  - Artifact should contain: Disk usage over time and at the failure.
  - Prove entry: none yet, has to be written
  - Prior art: Garbee/runner-resource-usage
- [ ] **Out of file handles, processes or threads**
  - Shows up as: Too many open files, unable to create native thread.
  - Artifact should contain: Limits and system-wide counts at the failure.
  - Prove entry: none yet, has to be written
  - Prior art: None found
- [ ] **Job hits its time limit or is cancelled**
  - Shows up as: The job is cancelled; later steps may not run.
  - Artifact should contain: Whatever was collected before the limit; thread dumps from the watchdog.
  - Prove entry: none yet, has to be written
  - Prior art: Apache Kafka CI (mumrah.substack.com/p/build-timeouts)
- [ ] **Runner lost (VM shut down, agent dies, network drops)**
  - Shows up as: The runner has received a shutdown signal, or lost communication with the server.
  - Artifact should contain: Nothing today: no step can upload. Evidence has to leave the machine while the job runs.
  - Prove entry: none yet, has to be written
  - Prior art: None found
- [ ] **Network or dependency download failure**
  - Shows up as: Build fails while resolving or downloading.
  - Artifact should contain: Console output.
  - Prove entry: none yet, has to be written
  - Prior art: Not searched yet

## Across all kinds

- [ ] **Which test was running when the JVM died**
  - Shows up as: Gradle reports the test of a dead JVM as finished.
  - Artifact should contain: tests-running-at-crash.txt from the Gradle init script. Maven and other build tools are not covered.
  - Prove entry: `abort, kill, halt, exit`
  - Prior art: None found
- [ ] **Recognise the same crash across runs**
  - Shows up as: Each artifact stands alone.
  - Artifact should contain: A stable signature per crash, so recurring crashes can be counted.
  - Prove entry: none yet, has to be written
  - Prior art: CASR (casr-core), ClickHouse CI trace similarity
- [ ] **Console output of the failed step without changing the step**
  - Shows up as: The collect action only gets the log if the step tees it to a file.
  - Artifact should contain: console-output.log and summary.txt.
  - Prove entry: none yet, has to be written
  - Prior art: None found
- [ ] **Ordinary failing test, including flaky exceptions thrown inside a test framework**
  - Shows up as: The test task fails; the console shows only the first line of the exception.
  - Artifact should contain: The JUnit report of the failing test, with the full stack trace and cause.
  - Prove entry: `fail`
  - Prior art: EnricoMi/publish-unit-test-result-action publishes the trace as a check annotation

