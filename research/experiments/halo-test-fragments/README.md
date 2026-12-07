# Halo's test programs in function fragments

Item #686. The fast runs keep a compiler cache per work; the test programs they
build (`tests/build-program.py`) are built in function fragments
(`--fragments function`) where that cache is kept, and whole where none is, as
the full check builds them and as the released program is built. This record
holds the question, the comparison and the result that would reject the change,
written before any number was measured, and then the numbers
([RESULTS.md](RESULTS.md)).

The proposal comes from item #651's measurement on Whitefoot's side (Halo's
build plus test after a one-line edit from 32.69 s to 22.93 s, a cold build
from about 65 s to 101 s, a processor-bound case 18% to 21% slower, measured on
Firn). That record is not in this repository; its figures are quoted from the
item, and what was measured and how is not known here. This record therefore
measures both sides again with one instrument, and compares shares, not the
absolute seconds.

## Question

Does building the test programs in function fragments make the build plus test
after an edit faster than the cached whole-program build, and at what cost in a
cold build, in the cache's size and in the test's own run time?

## Comparison

Both sides on the same machine (the fast workflow's runner), the same commit
apart from the build mode, the same instrument: the engine's recorded wall time
of the test `oracle` (build and run), and the compiler's `--report` line for the
build where the log shows it.

- before: the cached whole-program build (main's `build-program.py` with only
  `--report` added, so the instrument is the same);
- after: the change.

Cases, each at least five runs, with the spread given (minimum, median,
maximum):

1. no edit (warm, every object reused);
2. a one-line edit in a rarely used function (`reduction_bit` in
   `lib/halo/vm/library-trig.wf`), a different equivalent text each run, so the
   cache cannot hold it;
3. a one-line edit in a function called from many places (`truthy` in
   `lib/halo/value/value.wf`), likewise;
4. cold: the program cache in a fresh directory for each run.

Also: the cache directory's size after ten consecutive runs with different
edits; and how often a cold build happens, answered from the mechanism (the
compiler pin is frozen, `fast-state.yml` warms main's cache after each push and
a work's first run copies it), checked against the reused counts of the runs.

## What would reject the change

Any one of these:

- the build plus test after a one-line edit (case 2) is not faster with
  fragments than with the cached whole build, taking each side's median and
  requiring the ranges not to overlap;
- the test `oracle`'s run time with fragments, after an edit, comes near the fast
  workflow's 15-minute step limit (more than 10 minutes);
- any oracle reply differs from `tests/halo-oracle/expected/`.

A smaller gain than #651's drop of about 30% does not reject the change; it is
reported with the difference.

## Not decided here

Whether the test programs should also move to `-O1`: it is decided with the
owner after this measurement, and no flag is changed here.
