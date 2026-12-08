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

## Result of comparison 1: the test named after an edit

Measured on 2026-12-07 through `run_tests`, on commits made from 218dc2a with
the edit of `reduction_bit` (`iand(x, 1)` becomes `iand(iand(x, K), 1)`, K odd,
a different K in each commit). The first ten requests were made together, five
naming `oracle` alone and five naming `oracle/lua-core/string-match` alone; the
engine runs one work's requests one after another on the work's lock, so the
job's seconds there include the wait for the lock. The plan was one request at a
time, which those ten were not; so each side was then measured again with five
requests made one at a time (commits from 218dc2a for the script, from 2b2c533
for `oracle`), which give the job's seconds without the wait. The workflow used
is the one on main, without the new build step, so the build is inside the
test's seconds.

| side | K | run | test s | job s |
| --- | ---: | --- | ---: | ---: |
| `oracle`, together | 3 | 47972163346 | 23.260 | 42 |
| | 7 | 47972173998 | 22.106 | 37 |
| | 11 | 47972151812 | 25.341 | 75 |
| | 15 | 47972139837 | 24.845 | 44 |
| | 19 | 47972168744 | 25.354 | 33 |
| one script, together | 5 | 47972157458 | 16.789 | 64 |
| | 9 | 47972178435 | 10.239 | 31 |
| | 13 | 47972184103 | 13.006 | 31 |
| | 17 | 47972135482 | 13.308 | 21 |
| | 21 | 47972146410 | 9.846 | 52 |
| one script, one at a time | 23 | 47972671422 | 9.791 | 17 |
| | 25 | 47972758521 | 11.594 | 19 |
| | 27 | 47972876294 | 9.647 | 17 |
| | 29 | 47973048693 | 9.885 | 18 |
| | 31 | 47973162321 | 10.140 | 17 |
| `oracle`, one at a time | 33 | 47974968082 | 21.913 | 30 |
| | 35 | 47975079449 | 21.856 | 30 |
| | 37 | 47975185610 | 20.806 | 28 |
| | 39 | 47975296068 | 21.559 | 29 |
| | 41 | 47975438466 | 19.958 | 27 |

Medians: `oracle`, together: test 24.845 s, job 42 s. One script, together: test
13.006 s, job 31 s. `oracle`, one at a time: test 21.559 s, job 29 s. One
script, one at a time: test 9.885 s, job 17 s.

Against the rejecting result written above:

- In the plan's conditions (one at a time) the one script's test is 11.7 s
  under the whole `oracle`'s and its job 12 s under; together, 11.8 s and 11 s.
  The whole `oracle`'s run alone is about 10 s over a script's (10.185 s against
  0.264 s, tree built), which is what both pairs show. At least 5 s: not
  rejected.
- The one script's job median is 17 s when the requests are made one at a time,
  as the plan says, and 31 s when they are made together, 1 s over the 30 s
  line: the difference is the wait for the work's lock, which a job's seconds
  contain. At most 30 s one at a time: not rejected. The reading made together
  is reported because the line was written for the job's seconds and it was
  missed there by 1 s.
- Of the one script's 9.9 s, the build after the edit is about 9.6 s (the
  front end, as #686 measured it) and the run about 0.3 s: this is the floor
  an edit leaves, which naming a part cannot lower.

## What the 40 s budget refuses, by the medians in the store

By the median of each test's time in the earlier fast runs (the readings above
before the change, which count the build inside the test):

- refused alone (median over 40 s): `hosts-vm` 280.7 s, `roots-mutant-open-upvalues`
  106.9 s, `roots-mutant-frame-closure` 93.7 s, `roots-mutant-constants` 90.7 s,
  `double-text` 60.4 s;
- allowed alone, refused together with another test of a median over 7.6 s:
  `oracle` 32.4 s and `hosts-lib` 39.3 s;
- never refused, no reading: a test no fast run timed.

`hosts-vm` (0.2 s with the programs built), `double-text` (0.16 s) and the
three mutants (8 to 10 s with a warm cache, in the #686 readings) are refused by
numbers from before #686's fragment builds and before the build left the tests'
time. A refused request leaves no reading, so those medians do not move: the
engine's median has no window of age (`fast_medians`), which is the cause. A
window on the median there would let them in on their present times; it is not
done in this work. `json`, `number` and `msgpack` have runners that build
their own programs and count that build, about the front end of one edit (7 to
10 s), inside the budget.

## What the check of the build step and the budget needs from a merge

The engine reads `wf-agents.toml` and `fast.yml` from main. Before the merge the
budget refuses nothing new and the build step does not run, so the following
are checked after it:

1. a commit with an edit, naming `oracle/lua-core/string-match`: the test's own
   seconds are under 2 s while the job holds the build (the step before it);
2. a commit that does not compile, naming the same test: the test is red with
   the compiler's message;
3. `hosts-vm` is refused for its budget, with its median named, and nothing runs.

What was checked before the merge. `gate-parts` checks, without a compiler,
what the Makefile says about what each test builds first: every test is in
exactly one of `PREBUILD_*` and `NOT_PREBUILT`, nothing in them is not a test,
every family's head has a `PREBUILD_`, and `make prebuild` (run for every test
and for two family names with `PREBUILD_DRY=1`, which builds nothing and checks
with `make -n` that make knows the target) goes to the target the table names,
says "builds nothing apart" for a `NOT_PREBUILT` name and fails for a name in
neither. Each condition was made to fail once, on research commits made with git
from the commit before it, on no branch:

| condition | planted change | run | what `gate-parts` said |
| --- | --- | --- | --- |
| a test in neither list | a name added to `TESTS` | 47971828165 | `zzz-unlisted` |
| a family head with no `PREBUILD_` | `zzz/*` added to `TEST_FAMILIES` | 47971816444 | `zzz/*(family)` |
| a target misspelled | `PREBUILD_hosts-vm = hosts-vm-programz` | 47974188583 | `hosts-vm(prebuild failed)` |
| an unknown name accepted | the unknown name's `exit 1` made `exit 0` | 47974202301 | `unlisted-test(prebuild accepted it)` |
| a test in both lists | `msgpack` added to `NOT_PREBUILT` | 47974207511 | `msgpack msgpack(prebuild said: prebuild: msgpack builds nothing apart)` |
| a name that is no test | `PREBUILD_zzz-gone = reference-lua` | 47974212493 | `zzz-gone(not a test)` |
| a wrong head of a name | the head cut at `-` instead of `/` | 47974192383 | `prebuild failed` for every test with a `-` or `/` |

`gate-parts` passes on this change's commits: 47971822690 (first form of the
check), 47974196996 (with the dispatch check) and the last. The first two rows
were planted on the first form of the check, the others on the form with the
dispatch check. What is not run before the merge: the step of `fast.yml` and
the real build `make prebuild` starts, which call the compiler.

## Comparison 2, after the merge

To be made from the engine's records, on the first 20 requests of ordinary
works after the merge (none in a batch of concurrent requests of one work):

```sql
select t.reading, j.millis/1000.0 as job_s, j.queued_millis/1000.0 as queued_s
from timed t join timed_jobs j on j.work = t.work and j.at = t.at
join works w on w.number = t.work join items i on i.number = w.item
where i.project = 'Halo-wf' and t.source = 'fast' and t.reading > :merge_reading
order by t.reading limit 20;
```

with the seconds of each test from `timed_tests` and the refused or stopped
requests from `short_of_time`. The lines are those under "What would reject
the change".
