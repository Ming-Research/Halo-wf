# Halo-wf — agent instructions

Halo is a Lua 5.1 engine written in Whitefoot with an embedding interface
(`lib/halo`), with the JSON and MessagePack packages its codec libraries bind
(`lib/json`, `lib/msgpack`), and the port of the double-to-text conversion
Redis's replies use (`lib/fpconv`). Firn-wf hosts it to run Redis scripts.

## Goal and first priorities

Halo shows what Whitefoot gives a dynamic-language runtime and exposes what it
lacks. Firn runs its Redis scripts on Halo, so Halo also does what Firn's
scripts need, with replies identical to the reference's (Redis 7.2.16, see
Reference); that is Firn's need, not Halo's own goal: it carries the
priority Firn gives it and, at equal priority, goes ahead of Halo's own
goal. Halo's own goal, as the owner set it on 2026-10-12: Halo becomes the
fastest Lua interpreter, in stages: first faster than PUC Lua 5.1.5,
ideally before the next Whitefoot release, then faster than the
fastest current interpreters (PUC Lua 5.4, LuaJIT 2.1's interpreter and
Luau's interpreter). The current yardstick for both stages is
[the fastest-interpreter baseline](research/experiments/halo-bench/RESULTS.md#fastest-interpreter-baseline).
When priorities conflict:

1. serve what Firn's scripts need, then reach the next end-to-end
   compatibility or performance experiment;
2. keep replies identical to the reference, with every safety check
   Whitefoot requires.

## Reference

- The reference is Redis 7.2.16 with its bundled Lua 5.1 (PUC Lua 5.1.5 with
  Redis's patches) on x86-64 Linux with glibc. `tests/halo-oracle`
  holds its recorded replies, which `.github/workflows/oracle-reference.yml`
  records on that platform; PUC's sources and Lua 5.1's test suite are
  further oracles, as is a format's specification for the JSON and
  MessagePack packages.
- Halo's source never names Redis: the host supplies `redis.call`, `KEYS`,
  `ARGV`, the reply conversions, the `EVAL` error reply and the script cache.

## Whitefoot

Halo builds with the compiler release `whitefoot.pin` names, through the
`whitefoot-kit` submodule, whose [downstream.md](whitefoot-kit/downstream.md)
holds the pin, reading the language at the pinned commit, trying an unmerged
Whitefoot change and upgrading Whitefoot.
The upgrade's benchmark is
`research/experiments/halo-bench` (`run.py --before-binary`).

Halo stays on `wf-fdb30312b4ce`, the release of the commit that Whitefoot's tag
`pre-spec-redesign` names (specification v0.176), and takes no part in the
periodic upgrade until the owner lifts this.

## Research and checks

- Research record: `research/investigations/` and `research/experiments/`;
  `research/investigations/halo/` holds the engine's design (`DESIGN.md`,
  `VM.md`), work order and falsifiers.
- Halo's performance comparisons build both sides with full LTO.
- Gate runners, hosts and oracle fixtures live in `tests/`; `research/`
  holds experiments, measurements and records.
- `make check`, the gate, is three groups (Makefile): core (the embedding
  probe, every oracle script at budgets 1, 7 and 1000, ordinary and under
  collector stress, the test host's double text against the table recorded on
  Redis, the design lint, and `gate-parts`, which checks that CI's jobs and
  the root controls' parts match the Makefile's), extended (the collector's
  root controls, the research hosts, the JSON package) and reference (the
  number library and the MessagePack package against Redis 7.2.16's bundled
  Lua built from source). CI runs it on every push as eight parallel jobs,
  each check in exactly one, so that no job builds more than three Whitefoot
  programs, nor more than one end-to-end test program: core, reference, the
  extended group's six parts (`check-roots-base`, one
  `check-roots-mutant-<label>` per collector mutant, `check-hosts-vm` and
  `check-hosts-lib-json`; `.github/workflows/check.yml`). It needs git, curl,
  Python 3, a C compiler, both submodules (`git clone --recurse-submodules`)
  and, on Linux, `/usr/bin/clang` and LLD of the LLVM major the pinned
  release names (`make toolchain` installs it).
- `make pin-ready` runs with the readiness check and refuses an experiment
  pin.
- Each test is a target in `TESTS` of the Makefile: each part's tests
  (`make part-tests PART=<part>`), then `design-ready` and `pin-ready`. CI
  runs each by itself through `whitefoot-kit/ci/run-tests.py`, which reports
  it as JUnit XML; `fast.yml` runs, by hand only, just the tests it is given
  ([downstream.md](whitefoot-kit/downstream.md#tests-in-ci)). A push to a
  branch the engine of wf-agents makes (`work-…`, `wf-try/…`) runs no check.
- The completion review uses [docs/review-checklist.md](docs/review-checklist.md).

## Reports

At completion a report also names any pin or submodule moved, any Whitefoot
gap filed, and the oracle comparison's result on the validated revision.
