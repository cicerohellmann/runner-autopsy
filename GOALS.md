# Goals

## The problem

A CI job on a hosted Linux runner crashes. The log says `exit value 134` or `Killed`, the machine is destroyed, and nobody can look at it. The crash comes back at random, and each time there is nothing to investigate.

## The goal

Make the runner keep the evidence of a crash and hand it over as one artifact, **without the repository that uses it having to change its build or its test steps**.

"Plug and play" means exactly this:

1. Two lines in a workflow: `setup` before the steps that can crash, `collect` after them.
2. No changes to build files, test code or the commands of other steps.
3. Sensible defaults; anything large or sensitive (heap dumps, raw cores) is opt-in.
4. It never fails a job by itself: what cannot be set up prints a warning.

## What can and cannot be plug and play

| | Why |
|---|---|
| **Can** | |
| Core dumps and native backtraces | A kernel pipe handler ignores the per-step core limit. Needs `sudo`. |
| JVM crash logs of every JVM | `JAVA_TOOL_OPTIONS` is inherited by all later steps. |
| The test that was running (Gradle) | An init script in the Gradle user home hooks every test task. |
| Runner load over time, kernel and system log | Background sampler started by `setup`; logs read by `collect`. |
| Failing test reports | Found by their standard locations. |
| Thread dumps of a hanging job | Watchdog started by `setup`, but the user has to say after how many minutes. |
| **Cannot, or only with a setting** | |
| A runner that disappears | No step runs afterwards. Evidence would have to be sent off the machine during the job, which needs a destination and credentials. |
| A job killed at its time limit | `collect` does not run. Only what the watchdog wrote earlier could be saved, and only if a later step still runs. |
| Console output of the failed step | A step cannot read another step's output. The step has to write it to a file, or it has to be fetched through the API after the job. |
| Container jobs and runners without `sudo` | The core handler cannot be installed. |
| The running test for Maven, Bazel, pytest and others | Each build tool needs its own hook. |
| macOS and Windows runners | Different crash mechanisms; not started. |
| A single line instead of two | Needs a JavaScript action with a post step instead of the two composite actions. Possible later. |

Known side effects on the host repository: every JVM prints a `Picked up JAVA_TOOL_OPTIONS` line, and a workflow that sets `JAVA_TOOL_OPTIONS` itself may override ours.

## What we are trying to catch

[COVERAGE.md](COVERAGE.md) is the full checklist, one box per kind of failure. In short:

- **The test JVM dies:** native abort, invalid memory access, illegal instruction, internal JVM error, JIT compiler crash, native stack overflow, native memory exhausted, Java heap exhausted, metaspace or thread limit exhausted, kernel out-of-memory kill, userspace out-of-memory kill, the JVM exiting by itself, hang or deadlock.
- **Another process dies:** Gradle daemon, Kotlin compile daemon, Gradle workers, non-Java tools.
- **The machine or the job fails:** disk full, out of file handles or threads, job time limit or cancellation, runner lost, network or download failure.
- **Across all kinds:** which test was running, recognising the same crash across runs, console output of the failed step, ordinary and flaky failing tests.

Nothing counts as caught until the [Prove workflow](.github/workflows/prove.yml) forces it on a real runner and finds the expected files.

## Sources

What exists already, and what this project takes from it. "Checked" means the repository was looked up on GitHub for existence, licence and last change; its code was not read. Everything else comes from search results and has not been opened.

### Reusable tools

| Source | Covers | State |
|---|---|---|
| [senzing-factory/github-action-core-dumps](https://github.com/senzing-factory/github-action-core-dumps) | Enable cores, gdb analysis, upload | Checked: Apache-2.0, active |
| [itamarst/gha-upload-cores](https://github.com/itamarst/gha-upload-cores) | Upload raw core and binary | Checked: MIT, last change 2022 |
| [step-security/workflow-telemetry-action](https://github.com/step-security/workflow-telemetry-action) | CPU, memory, I/O over time | Checked: Apache-2.0, active |
| [Garbee/runner-resource-usage](https://github.com/Garbee/runner-resource-usage) | CPU, memory, disk samples with thresholds | Checked: MIT |
| [CASR](https://docs.rs/crate/casr/2.8.1/source/README.md) | Clusters crashes from core dumps by backtrace | Not checked |

### Patterns to copy

| Source | Pattern |
|---|---|
| [Apache Kafka CI: Build Timeouts](https://mumrah.substack.com/p/build-timeouts) | Thread dumps of all Gradle processes shortly before the time limit |
| [Thread dump from a timed-out GitHub Actions test](https://dev.to/maschiojv/how-i-got-a-thread-dump-from-a-timed-out-github-actions-test-hpp) | `jcmd Thread.print` in a step that runs on failure or cancellation |
| [Camunda pull request 67575](https://github.com/camunda/camunda/pull/67575) | `hs_err` logs and JVM cores routed to a folder and uploaded on failure |
| [Apache Pulsar issue 26659](https://github.com/apache/pulsar/issues/26659) | `hs_err` kept as a short-lived artifact |
| [OpenJDK JEP 279](https://openjdk.org/jeps/279) and `test/failure_handler` in the JDK | What to gather after a failure or timeout: stacks, cores, processes, load |
| [ClickHouse: trace similarity](https://clickhouse.com/blog/trace-similarity-stack-traces.md) | Grouping crash traces from CI and opening issues for new ones |
| [glibc memory allocation tunables](https://www.sourceware.org/glibc/manual/2.41/html_node/Memory-Allocation-Tunables.html) | Stricter heap checking to find the cause of heap corruption, not just the crash |

### Dropped

| Source | Reason |
|---|---|
| `catchpoint/workflow-telemetry-action` | Repository no longer exists; the step-security fork replaces it |
| `getsentry/coredump-uploader` | Archived |
| `Dynatrace/superdump` | Archived |
| `tsviz/actions-runner-telemetry` | No licence |

### Nothing found

No tool or write-up was found for: heap dumps on `OutOfMemoryError` in CI, userspace out-of-memory kills, a JVM that exits by itself, crashes of the Gradle daemon, Kotlin daemon and Gradle workers, exhausted file handles or threads, a lost runner, and which test was running at a crash.

The search so far is 14 queries. Not yet searched: plugins for GitLab CI, Jenkins, Buildkite and CircleCI, and how Chromium, Firefox, LLVM, Rust and Kubernetes handle this.
