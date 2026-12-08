# Halo's fast check in seconds

Item #813. An agent names tests to `run_tests`; the engine runs Halo's fast
workflow (`.github/workflows/fast.yml`) on the owner's 14900K and gives back
what became of each. This record holds what the item's figures rest on, the
question, the comparison and the result that would reject the change, written
before the measurements of the change, and then the measurements.

## What the records say before the change

All figures from the engine's store (tables `timed`, `timed_tests`,
`timed_jobs`), Halo's fast runs, read on 2026-12-07; "passed" readings only.

- The median of a test's time in all earlier fast runs, which is what the
  engine's budget refuses by (`fast_medians` in wf-agents,
  `crates/driver/src/timed.rs`; no window of age):
  `hosts-vm` 280.7 s (20 readings), `roots-mutant-open-upvalues` 106.9 s,
  `roots-mutant-frame-closure` 93.7 s, `roots-mutant-constants` 90.7 s,
  `double-text` 60.4 s, `hosts-lib` 39.3 s, `oracle` 32.4 s (68 readings),
  `coroutine-witnesses` 10.6 s, `design-lint` 1.1 s, `roots-base` 0.9 s, the
  rest under 1 s.
- Of the readings since 12-04, the slow ones are the measurement runs of #686
  (fragment builds) and #690 (compile time). `compile-time` and
  `compile-time-trial-N` are in no Makefile or workflow on main; `git log -S`
  finds `compile-time-trial` in neither. `hosts-vm`'s median comes from the
  whole-program cold builds before #686.
- The queue: 60 jobs of works 686 and 690 queued 83 s on average, 22 of them
  over 60 s, all in batches of 12 to 20 requests created within about 40 s of
  each other; the requests that were not in a batch queued 1 to 3 s. That
  machine's runners also took 6 jobs of Whitefoot (2,055 s together) and 19 of
  wf-agents in the same windows. The store holds no reason for a wait, so that
  the members of a batch waited behind each other and the others' jobs is
  inferred.

## Readings with the tree built (run_tests on 198ac75, one request each)

Runs 47969154421, 47969149591 and 47969443593. The first test of a request
built nothing (its 0.2 s is the run alone), the work's build being main's.

| test | seconds |
| --- | ---: |
| `oracle` | 10.185 |
| `oracle/coroutines` | 7.079 |
| `oracle/lua-core` | 0.915 and 1.016 |
| `roots-base` | 0.766 |
| `oracle/redis-api` | 0.567 |
| `oracle/libs` | 0.364 |
| `oracle/apps` | 0.264 |
| `oracle/apps/hash-cas`, `oracle/lua-core/string-match` | 0.264 |
| `oracle/probe` | 0.214 |
| `hosts-lib`, `hosts-vm` | 0.214 |
| `double-text` | 0.164 |

A change of a source file costs the compiler's front end again in each program
the named tests build: 6.7 to 10.8 s on an idle machine and up to 22.6 s on a
busy one, a cold build 37 to 70 s (`research/experiments/halo-test-fragments/RESULTS.md`).
whitefoot-kit's `ci/run-tests.py` times the whole `make <target>` (`run_one`), and the end-to-end test program is a
prerequisite of `oracle`, `double-text` and `roots-base`, so the first test
named after a change carries the build in its time.

## Question

Does the fast check, with the build outside the tests' time, a budget of 40 s
for the tests alone, and the named tests' guidance in the declaration, keep a
typical request (an edit of a source file, one oracle script named) to a few
seconds of test and to a job of at most 30 s, where naming the whole `oracle`
costs the whole run on top?

## Comparison

1. Before the merge, by `run_tests` on commits made from this work's last
   commit with the edit of `reduction_bit` in `lib/halo/vm/library-trig.wf`
   that #686 used (`iand(x, 1)` becomes `iand(iand(x, K), 1)` with an odd K,
   a different K for each commit, so the cache cannot hold it): the test
   `oracle` named alone against `oracle/lua-core/string-match` named alone,
   five commits each, the requests made together on the one machine. The
   measures: the engine's recorded seconds of the test and of the job. These
   runs use the workflow as main holds it, since the engine asks for it on
   main, so the build is still inside the test's time; what they compare is
   the choice of the test named.
2. After the merge, the first 20 ordinary requests of works (no batch of
   concurrent requests of one work): the median and the 90th percentile of the
   tests job's seconds, the queue's median, the largest seconds of any test of
   the request, and the requests the budget refused or stopped
   (`short_of_time`). The figures before are the item's (median 99 s, 90% 197 s,
   queue mean 77 s, from 50 runs since 12-06), which contain #686's and #690's
   own measurements, so the after is judged against the lines below as well.

## What would reject the change

Written before the measurements of the change.

- Comparison 1: the median seconds of the job for the one script are not at
  least 5 s less than for the whole `oracle`, or the one-script median is over
  30 s: then naming the part does not buy seconds and the guidance to name it is
  withdrawn.
- Comparison 2: the median of the tests job over 30 s, its 90th percentile over
  90 s, the queue's median over 10 s, any test's own seconds over 40 s, or a
  request refused or stopped for a test whose reading after the merge is under
  10 s. Where a line is missed, the cause is looked for in the records of those
  requests before any other change.
