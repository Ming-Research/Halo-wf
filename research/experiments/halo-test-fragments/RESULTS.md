# Results: Halo's test programs in function fragments

The question, the comparison and the result that would reject the change are in
[README.md](README.md), written before any number below. Measured on 2026-12-06
on the fast workflow's runner (the 14900K), through `run_tests`, by item #686.

## Method

- **Instrument.** The engine's recorded wall time of the test `oracle`, which is
  the build of the end-to-end test program plus the whole oracle run (embedding
  probe, every script at three budgets, ordinary and under collector stress),
  and the compiler's own `--report` line. Neither the engine's records of a
  fast run nor its log shows the report line to an agent, so each measured
  commit carried a measurement-only copy of `tests/build-program.py` that
  appended the line to a file, and a replacement of the target `build-flags`
  that printed the file's last line and the cache directory's size and then
  failed, so that its text came back in the result. Every run named the tests `oracle`, then the replaced
  `build-flags`.
- **Sides.** Before: main's code at `5455e3c` with that script changed only to
  ask for `--report` and build whole (the cached whole-program build). After:
  the change at `12f3f34`, with the script's report appended to the file. The
  commits were made with `git commit-tree` on those two bases and pushed by the
  engine; they are on no branch.
- **Edits.** Case a: `reduction_bit` in `lib/halo/vm/library-trig.wf`, one
  statement replaced by an equivalent pair, `iand(x, 1)` becoming
  `iand(iand(x, K), 1)` bound to a name (K odd: 1, 3, 7, 15, 31, 63). Case b:
  `is_nil` in `lib/halo/vm/state.wf`, which about ninety places call,
  `k == 0` becoming `iand(k, K) == 0` (K: 7, 15, 31, 63, 127, 255; kinds are at
  most 7). A different K each run, so the cache cannot hold the edited text.
  The grammar does not allow a call in that position, so each edit is two lines
  where the item says one.
- **Cold.** A fresh cache directory for each run (a measurement-only change of
  the Makefile's program cache), with an edit not built before.
- **Concurrency.** The requests of one return ran partly at the same time on the
  one machine, in an order the engine does not give, so some of each side's runs
  shared the machine with another run (the front end's time ranges from 6.7 s
  to 22.6 s for the same work). Each run's own report line is matched to the run
  by a tag in the line. Two cold runs of the after side, whose commits had the
  same inputs as a before run that finished first, did not build; they are not
  cold readings, and they are used below as test-only readings.

## The build plus test after one edit (the test `oracle`, seconds)

| case | side | runs | min | median | max |
| --- | --- | ---: | ---: | ---: | ---: |
| a, rarely used function | before (whole, cached) | 6 | 28.579 | 29.178 | 35.661 |
| a, rarely used function | after (fragments) | 6 | 17.691 | 20.282 | 22.316 |
| b, function called throughout | before | 6 | 28.519 | 31.286 | 32.850 |
| b, function called throughout | after | 6 | 17.891 | 18.978 | 21.957 |

The ranges of the two sides do not overlap in either case. The median falls by
30.5% (a) and 39.3% (b). The drop in the item's measurement, from Whitefoot's
side, was about 30% (32.69 s to 22.93 s); that record is not in this repository.
Here the figures are the whole `oracle` test, which the engine times from the
start of the build to the end of the stress run.

The compiler's report on the same runs:

| | fragments | compiled | front end ms | compile ms | link ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| after, a | 1725 | 1 to 2 | 6885 to 10359 | 49 to 68 | 94 to 110 |
| after, b | 1725 | 1 to 2 | 6661 to 9159 | 41 to 73 | 484 to 641 |
| before, a | 1 | 1 | 6773 to 9751 | 10879 to 11665 | 30 to 41 |
| before, b | 1 | 1 | 6702 to 10795 | 10744 to 11169 | not shown |

A one-line edit compiles one or two fragments of 1725, also in `is_nil`, which
is called throughout: the callers are not rebuilt. The whole build's compile
phase (about 11 s) falls to under 0.1 s; what is left is the front end (6.7 s
to 10.8 s on both sides) and, after, the link of the fragments (0.1 s to 0.6 s).
The front end is now the largest part of the build and is the same on both sides.

## A cold build

| side | runs | min | median | max |
| --- | ---: | ---: | ---: | ---: |
| before (whole, cached), `oracle` s | 5 | 36.481 | 37.383 | 40.825 |
| after (fragments), `oracle` s | 5 | 50.540 | 51.155 | 69.774 |

The median is 36.8% longer. Compile phase, median: 13.4 s whole against 26.4 s
in fragments; front end 12.8 s and 12.7 s; link 0.03 s and 1.3 s. The slowest
after run (69.774 s: front end 22.6 s, compile 34.6 s) ran beside another run.
All five after runs compiled 1742 objects and reused none; all five before runs
compiled 18 and reused none. A cold cache holds 157.1 MiB of this program's
fragments, against 147.7 MiB for the whole build.

## The test's own run time

An `oracle` run that built nothing (the program was up to date) took, with the
fragment-built program, 10.582, 10.739, 10.336 and 10.332 s (median 10.46 s),
and with a whole-built program, 10.835 and 10.838 s. The fragment-built
program is not slower on Halo's oracle (3.5% faster in the medians; two
readings of the whole build). The 18% to 21% slower processor-bound case of the
item's measurement was measured on Firn and is not reproduced here.

## The cache's size and when a build is cold

The program cache directory, which holds main's warmed fragments of every test
program, was 716,624 KB at the first reading and 742,648 KB at the largest of
the 24 edit builds that followed (12 on each side; the readings do not
separate the sides): about 1 MB for each one-line-edit build. Ten
consecutive edits add about 10 MB to a cache of about 700 MB.

A cold build happens when the program's fragments are not in the cache: the
compiler pin is frozen, so only after the compiler or the cache directory is
replaced (a new work copies main's cache, which `fast-state.yml` warms after
each push to main). The first fast run after this change merges, with main's
cache holding whole-program entries only, builds the programs cold once.

## Against the rejecting results

- The build plus test after a one-line edit is faster with fragments in both
  cases, with no overlap of ranges: not rejected.
- The `oracle` run time with fragments after an edit is at most 22.3 s, and a
  cold run at most 69.8 s: far from the ten minutes, not rejected.
- Every `oracle` run passed on both sides: no reply differed from
  `tests/halo-oracle/expected/`.

## Not done, and what it leaves open

- Case 3 of the record named `truthy` (`lib/halo/value/value.wf`); the runs used
  `is_nil` (`lib/halo/vm/state.wf`) instead. Each run needs an edit that changes
  the function's text and leaves its result unchanged, with a different text
  every time; `truthy` holds no integer or other expression that can vary that
  way, while `is_nil` holds one and is called from about ninety places (`truthy`
  from about thirty).
- Case 1 of the record (no edit, all objects reused) was not measured as a
  build: with nothing changed the program is already up to date and is not
  built; its readings are the up-to-date runs above.
- Whether the test programs should move to `-O1` is not measured and not
  changed here.
- The measurement ran on one machine at a time other works also used.
