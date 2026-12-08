# Halo's canonical checks. `make check` is the gate a revision passes before
# it merges into main; CI runs the same targets.

PY ?= python3

# Every path is relative to this Makefile, so each target works from any
# working directory.
ROOT := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))
# What the builds make: build/, or HALO_BUILD where it is set, as fast.yml sets
# it to the build kept for one work outside the checkout.
BUILD := $(or $(HALO_BUILD),$(ROOT)/build)

# The live design trees of Design-skill's form: every root node file directly
# under design/ except the log and the constitution, so a tree is linted in
# the same change that adds it. Halo's tree is now in the form of wf-agents'
# engine (design/decisions/, which the engine checks), and no node file of the
# older form is left, so this list is empty and design-lint and design-ready
# pass with "no live tree".
DESIGN_TREES := $(filter-out log constitution,$(basename $(notdir $(wildcard $(ROOT)/design/*.md))))

# The revision a design-tree change is reviewed against. CI selects it per
# event with design/skill/review-base.sh.
DESIGN_REVIEW_BASE ?= origin/main

# The pinned Whitefoot compiler: whitefoot.pin, make compiler, pin-ready and
# WHITEFOOTC come from the whitefoot-kit submodule, shared with the other
# projects written in Whitefoot (whitefoot-kit/downstream.md).
include $(ROOT)/whitefoot-kit/whitefoot.mk

# The tests, as CI and the engine of wf-agents name them: each a target that
# CI runs by itself through whitefoot-kit/ci/run-tests.py, which reports it as
# JUnit XML (whitefoot-kit/downstream.md, "Tests in CI").
include $(ROOT)/whitefoot-kit/tests.mk

# The test programs (the end-to-end test program, the collector mutants,
# halo-vm's two and halo-lib's two) are built by tests/build-program.py, which compiles only
# when the compiler or a file of the program's graph and packages has changed
# since the program was last built, by their content, so a run that changed
# nothing a program uses does not build it again. With WHITEFOOT_CACHE set, as
# fast.yml sets it, the compiler keeps its cache in WHITEFOOT_CACHE/halo, one
# for every program, builds the program in function fragments and builds again
# only the fragments an edit changed; without it, as in check.yml, it builds
# the whole program without a cache, as the released program is built, so the
# check before a merge runs whole-built test programs. The json, number and
# msgpack runners read WHITEFOOT_CACHE themselves (tests/compiler_cache.py).
PROGRAM_CACHE := $(if $(WHITEFOOT_CACHE),$(WHITEFOOT_CACHE)/halo)
BUILD_PROGRAM = $(PY) -B $(ROOT)/tests/build-program.py --compiler $(WHITEFOOTC) $(if $(PROGRAM_CACHE),--cache $(PROGRAM_CACHE))
export PROGRAM_CACHE

# A test may also be named by a pattern of names, each run by the target after
# the `=` with TEST_NAME set to the name given (whitefoot-kit/tests.mk):
# `oracle/<group>/<script>` is one oracle script and `oracle/<group>` every
# script of a group, each in both modes at budgets 1, 7 and 1000, and
# `oracle/probe` the embedding probe alone.
TEST_FAMILIES := oracle/*=oracle-script

# The collector's mutant controls (tests/halo-gc/controls.sh),
# one part each; gate-parts checks that controls.sh lists the same labels.
ROOTS_MUTANTS := open-upvalues frame-closure constants
ROOTS_MUTANT_TARGETS := $(ROOTS_MUTANTS:%=roots-mutant-%)
ROOTS_MUTANT_CHECKS := $(ROOTS_MUTANTS:%=check-roots-mutant-%)

# The parts of `make check`, each a `check-<part>` target and one CI job
# (.github/workflows/check.yml's matrix): the core group, the extended group's
# parts and the reference group.
EXTENDED_PARTS := roots-base $(ROOTS_MUTANTS:%=roots-mutant-%) hosts-vm hosts-lib-json
GATE_PARTS := core $(EXTENDED_PARTS) reference

# The tests of each part, each a target CI's job of the part runs by itself,
# after the compiler's download; a part not listed here is one test, of its
# own name. `make part-tests PART=<part>` prints one part's, one a line.
# TESTS is every part's, each in exactly one part, and the two checks of
# design-readiness.yml.
PART_TESTS_core := oracle double-text design-lint gate-parts build-flags
PART_TESTS_hosts-lib-json := hosts-lib json
PART_TESTS_reference := number msgpack
TESTS := $(foreach part,$(GATE_PARTS),$(or $(PART_TESTS_$(part)),$(part))) design-ready pin-ready

# What each test builds before it runs, so that the fast workflow builds it in
# a step of its own and the test's time (which the engine's budget holds to 40
# seconds) is its run alone. `PREBUILD_<test>` is the target that builds it; a
# name of a family (`oracle/<group>/<script>`) is its head, the part before the
# first `/`. A test that builds no program before it runs is in NOT_PREBUILT:
# the design checks and gate-parts build none, `json`'s runner builds its own
# program, and a mutant's build is of a mutated copy of the tree made inside
# the test, which cannot be built apart. Every name of TESTS is in exactly one
# of the two, and every family's head has a `PREBUILD_` (gate-parts checks it),
# so a new test cannot leave its build in the budget unnoticed.
PREBUILD_oracle = $(E2E_TEST)
PREBUILD_double-text = $(E2E_TEST)
PREBUILD_roots-base = $(E2E_TEST)
PREBUILD_hosts-vm = hosts-vm-programs
PREBUILD_hosts-lib = hosts-lib
PREBUILD_number = reference-lua
PREBUILD_msgpack = reference-lua
PREBUILT = $(patsubst PREBUILD_%,%,$(filter PREBUILD_%,$(.VARIABLES)))
NOT_PREBUILT = design-lint gate-parts build-flags design-ready pin-ready json $(ROOTS_MUTANT_TARGETS)

.PHONY: check check-core check-extended check-reference \
	check-roots-base $(ROOTS_MUTANT_CHECKS) check-hosts-vm check-hosts-lib-json \
	oracle double-text roots roots-base $(ROOTS_MUTANT_TARGETS) hosts hosts-vm hosts-lib json \
	reference-lua number msgpack design-lint design-ready gate-parts build-flags part-tests oracle-script hosts-vm-programs test-programs prebuild FORCE

# `make check` runs three groups: the core (the embedding probe, the oracle
# corpus, the double texts, the design lint, gate-parts and build-flags), the extended
# checks that need no reference build (the collector's root controls and the
# host's protection controls, the research hosts, the JSON package) and the
# checks against Redis 7.2.16's bundled Lua built from source (the number
# library, the MessagePack package). `check` and `check-extended` are made of
# their parts, so they run exactly what CI's jobs run.
check: $(GATE_PARTS:%=check-%)
check-core: compiler $(PART_TESTS_core)
check-extended: $(EXTENDED_PARTS:%=check-%)
check-reference: compiler $(PART_TESTS_reference)

# CI runs each part as a parallel job, so that no job builds more than three
# Whitefoot programs, nor more than one end-to-end test program, and the
# slowest job bounds the gate's time. The extended group's parts: the root
# controls except the mutants (check-roots-base, which builds the oracle's
# test program), one per mutant (each builds its own test program), halo-vm's
# smoke and suite (check-hosts-vm, two programs), and the other hosts' builds
# with the JSON package (check-hosts-lib-json, three programs). Each check of
# the extended group is in exactly one part.
check-roots-base: compiler roots-base
$(ROOTS_MUTANT_CHECKS): check-roots-mutant-%: compiler roots-mutant-%
check-hosts-vm: compiler hosts-vm
check-hosts-lib-json: compiler $(PART_TESTS_hosts-lib-json)

part-tests:
	@$(if $(filter $(PART),$(GATE_PARTS)),printf '%s\n' $(or $(PART_TESTS_$(PART)),$(PART)),echo "no part of the gate is named '$(PART)'" >&2; exit 1)

# The parts stay in step, checked without compiling anything: check.yml's
# matrix runs exactly GATE_PARTS, each once, so every check of `make check`
# has a CI job; controls.sh's parts (ROOTS_PART=list) are exactly base and one
# mutant-<label> per ROOTS_MUTANTS label, so every roots part has a target; and
# every test and every family of tests says what it builds first (PREBUILD_*
# and NOT_PREBUILT above), so the fast workflow's build step misses none.
GATE_WORKFLOW := $(ROOT)/.github/workflows/check.yml
ROOTS_SCRIPT := $(ROOT)/tests/halo-gc/controls.sh
gate-parts:
	@ci=$$(sed -n 's/^[ -]*part: *//p' $(GATE_WORKFLOW) | sort | tr '\n' ' '); \
	gate=$$(printf '%s\n' $(GATE_PARTS) | sort | tr '\n' ' '); \
	if [ "$$ci" != "$$gate" ]; then \
		echo "gate parts: check.yml's matrix runs [ $$ci], make check runs [ $$gate]"; exit 1; fi; \
	listed=$$(ROOTS_PART=list sh $(ROOTS_SCRIPT)) || { echo "gate parts: controls.sh did not list its parts"; exit 1; }; \
	roots=$$(printf '%s\n' $$listed | sort | tr '\n' ' '); \
	want=$$(printf '%s\n' base $(ROOTS_MUTANTS:%=mutant-%) | sort | tr '\n' ' '); \
	if [ "$$roots" != "$$want" ]; then \
		echo "gate parts: controls.sh lists [ $$roots], the Makefile has targets for [ $$want]"; exit 1; fi; \
	set -f; prebuilt=" $(PREBUILT) "; unbuilt=" $(NOT_PREBUILT) "; tests=" $(TESTS) "; bad=""; \
	for t in $(TESTS); do \
		in_prebuilt=0; in_unbuilt=0; \
		case "$$prebuilt" in *" $$t "*) in_prebuilt=1 ;; esac; \
		case "$$unbuilt" in *" $$t "*) in_unbuilt=1 ;; esac; \
		[ $$((in_prebuilt + in_unbuilt)) = 1 ] || bad="$$bad $$t"; \
	done; \
	for t in $(PREBUILT) $(NOT_PREBUILT); do \
		case "$$tests" in *" $$t "*) ;; *) bad="$$bad $$t(not a test)" ;; esac; \
	done; \
	for f in $(foreach family,$(TEST_FAMILIES),$(firstword $(subst /, ,$(firstword $(subst =, ,$(family)))))); do \
		case "$$prebuilt" in *" $$f "*) ;; *) bad="$$bad $$f/*(family)" ;; esac; \
	done; \
	for pair in $(foreach t,$(PREBUILT),$(t)=$(PREBUILD_$(t))) oracle/probe=$(PREBUILD_oracle) oracle/apps/hash-cas=$(PREBUILD_oracle); do \
		t=$${pair%%=*}; want=$${pair#*=}; \
		got=$$($(MAKE) --no-print-directory prebuild TEST_NAME="$$t" PREBUILD_DRY=1 2>&1) || { bad="$$bad $$t(prebuild failed)"; continue; }; \
		[ "$$got" = "prebuild: $$t -> $$want" ] || bad="$$bad $$t(prebuild said: $$got)"; \
	done; \
	for t in $(NOT_PREBUILT); do \
		got=$$($(MAKE) --no-print-directory prebuild TEST_NAME="$$t" PREBUILD_DRY=1 2>&1) || { bad="$$bad $$t(prebuild failed)"; continue; }; \
		[ "$$got" = "prebuild: $$t builds nothing apart" ] || bad="$$bad $$t(prebuild said: $$got)"; \
	done; \
	if $(MAKE) --no-print-directory prebuild TEST_NAME=unlisted-test > /dev/null 2>&1; then bad="$$bad unlisted-test(prebuild accepted it)"; fi; \
	if [ -n "$$bad" ]; then \
		echo "gate parts: not in exactly one of PREBUILD_* and NOT_PREBUILT, not a test, or prebuild does not do what they say:$$bad"; exit 1; fi; \
	echo "gate parts: check.yml's $(words $(GATE_PARTS)) jobs match make check's parts; controls.sh's parts match roots-base and the $(words $(ROOTS_MUTANTS)) mutant targets; each of the $(words $(TESTS)) tests and each family says what it builds first, and make prebuild follows it"

# What `prebuild` builds for a test name: the target of its PREBUILD_, nothing
# for a name in NOT_PREBUILT, and UNKNOWN for a name in neither. A name's head is
# the part before the first `/`.
fast-head = $(firstword $(subst /, ,$(1)))
prebuild-of = $(if $(filter $(call fast-head,$(1)),$(NOT_PREBUILT)),,$(if $(filter $(call fast-head,$(1)),$(PREBUILT)),$(PREBUILD_$(call fast-head,$(1))),UNKNOWN))

# Builds what the test named in TEST_NAME builds before it runs, for the fast
# workflow's step that builds apart from the budget. A name in neither list
# fails, and says so. With PREBUILD_DRY set it builds nothing: it says which
# target it would build and checks that make knows the target (gate-parts runs
# it so, for every test). The recipe reads the name from the environment, not
# from make's text, so that the name cannot change the command.
prebuild:
	@target='$(call prebuild-of,$(TEST_NAME))'; \
	case "$$target" in \
		UNKNOWN) echo "prebuild: '$$TEST_NAME' is in neither PREBUILD_* nor NOT_PREBUILT" >&2; exit 1 ;; \
		'') echo "prebuild: $$TEST_NAME builds nothing apart" ;; \
		*) if [ -n "$(PREBUILD_DRY)" ]; then \
			echo "prebuild: $$TEST_NAME -> $$target"; exec $(MAKE) -n --no-print-directory $$target > /dev/null; fi; \
			exec $(MAKE) --no-print-directory $$target ;; \
	esac

# The end-to-end comparison: tests/halo-e2e builds a test
# program that runs scripts through pkg::embed and an in-memory host, and its
# runner compares every script of tests/halo-oracle at
# budgets 1, 7 and 1000, in ordinary and collector-stress modes, byte for
# byte with Redis 7.2.16's recorded replies. The same program's embedding
# probe, run with three arguments, checks the engine lifecycle, budget
# continuation, host outcomes and collector roots, and exits with the number
# of the first failed observation. In each mode the runner first checks the
# Redis error replies' text and locations, 1,003 binary inputs to
# redis.sha1hex against Python's hashlib, and the 64 MiB heap limit followed
# by a script on the same engine. The target exits nonzero on any probe
# failure or difference in either mode, after running all three, and keeps
# each mode's report and actual replies under build/halo-e2e/ for
# inspection. The test
# program is built with the graph always named by the same relative path so
# that the compiler's cache key stays stable. Its recipe always runs, and
# build-program.py compiles only when the program's inputs changed.
E2E := $(BUILD)/halo-e2e
E2E_TEST := $(E2E)/test
E2E_ONE = cd $(ROOT) && $(PY) -B tests/halo-e2e/run.py \
	--compiler $(WHITEFOOTC) --binary $(E2E_TEST) --budgets 1,7,1000 --scratch-root $(E2E)
E2E_RUN = $(E2E_ONE) --verify-errors --verify-sha1 --verify-memory
E2E_PROBE = if $(E2E_TEST) probe probe probe < /dev/null; then echo "embedding probe: passed"; \
	else echo "embedding probe: failed observation $$?"; status=1; fi

$(E2E_TEST): $(PIN) $(WHITEFOOTC) FORCE
	@$(BUILD_PROGRAM) --graph $(ROOT)/tests/halo-e2e/modules.wfg --entry test -o $@

oracle: $(E2E_TEST)
	@rm -rf $(E2E)/ordinary $(E2E)/stress
	@status=0; \
	$(E2E_PROBE); \
	$(E2E_RUN) --report $(E2E)/ordinary.md --actual $(E2E)/ordinary || status=1; \
	$(E2E_RUN) --gc-stress --report $(E2E)/stress.md --actual $(E2E)/stress || status=1; \
	exit $$status

# One name of the `oracle/*` family (TEST_FAMILIES): the probe, or the scripts
# it names in both modes, without the checks of errors, sha1 and memory that
# only `oracle` runs. run.py refuses a name that is no group or script.
ORACLE_PART = $(patsubst oracle/%,%,$(TEST_NAME))
oracle-script: $(E2E_TEST)
	@case '$(TEST_NAME)' in \
	  oracle/?*) ;; \
	  *) echo "oracle-script: TEST_NAME must be oracle/probe, oracle/<group> or oracle/<group>/<script>, not '$(TEST_NAME)'" >&2; exit 2 ;; \
	esac; \
	case '$(ORACLE_PART)' in *[!A-Za-z0-9_./-]*|*..*) echo "oracle-script: '$(TEST_NAME)' is not a script's name" >&2; exit 2 ;; esac
	@status=0; \
	if [ '$(ORACLE_PART)' = probe ]; then $(E2E_PROBE); exit $$status; fi; \
	rm -rf $(E2E)/ordinary $(E2E)/stress; \
	$(E2E_ONE) --scripts '$(ORACLE_PART)' --report $(E2E)/ordinary.md --actual $(E2E)/ordinary || status=1; \
	$(E2E_ONE) --scripts '$(ORACLE_PART)' --gc-stress --report $(E2E)/stress.md --actual $(E2E)/stress || status=1; \
	exit $$status

# The double texts (tests/redis-double-text): the same test
# program writes each of the 18,235 doubles that redis-server 7.2.16 wrote in a
# measured table, as a double reply and as a redis.call argument, with the test
# host's rules and the fpconv package (lib/fpconv), and the runner requires
# every text byte for byte. It first requires the table's pinned row count and
# digest, and shows that the table rejects an exact-shortest formatter.
double-text: $(E2E_TEST)
	@cd $(ROOT) && $(PY) -B tests/redis-double-text/check.py --binary $(E2E_TEST)

# The collector's removed-root controls (tests/halo-gc): the
# local root cases pass with the oracle's test program, and fail once a sole
# root is hidden or one marking call is removed and rebuilt in a copy. The
# same script runs the test host's protection controls: the global-write,
# string-metatable-readonly and readonly-library-tables oracle scripts fail
# once the host leaves the globals table or the string metatable writable, or
# marks only those two and no table reachable from them. `roots` runs all of
# it; `roots-base` runs the self-tests (classifier and selection), the
# controls that need the oracle's test program and the protection controls,
# and `roots-mutant-<label>` builds one mutant in a copy and checks that its
# control fails by a detected result. Each check is in exactly one of
# `roots-base` and the mutant targets.
ROOTS_CONTROLS = WHITEFOOTC=$(WHITEFOOTC) sh $(ROOT)/tests/halo-gc/controls.sh
roots: $(E2E_TEST)
	@ROOTS_PART=all $(ROOTS_CONTROLS) $(E2E_TEST) $(BUILD)/halo-roots

roots-base: $(E2E_TEST)
	@ROOTS_PART=base $(ROOTS_CONTROLS) $(E2E_TEST) $(BUILD)/halo-roots

$(ROOTS_MUTANT_TARGETS): roots-mutant-%: $(PIN) $(WHITEFOOTC) FORCE
	@ROOTS_PART=mutant-$* $(ROOTS_CONTROLS) $(BUILD)/halo-roots

# The research hosts that use the engine's interfaces directly build, and
# halo-vm's smoke and suite pass, so an interface change reaches them. `hosts`
# is two parts, each building two programs: `hosts-vm` builds and runs
# halo-vm's smoke and suite, and `hosts-lib` builds halo-lib's run entry and
# the benchmark host without running them.
HOSTS := $(BUILD)/halo-hosts
hosts: hosts-vm hosts-lib

hosts-vm: hosts-vm-programs
	@$(HOSTS)/vm-smoke && echo "halo-vm smoke: passed"
	@$(HOSTS)/vm-suite && echo "halo-vm suite: passed"

hosts-vm-programs: $(PIN) $(WHITEFOOTC) FORCE
	@$(BUILD_PROGRAM) --graph $(ROOT)/tests/halo-vm/modules.wfg --entry smoke -o $(HOSTS)/vm-smoke
	@$(BUILD_PROGRAM) --graph $(ROOT)/tests/halo-vm/modules.wfg --entry suite -o $(HOSTS)/vm-suite

# What fast-state.yml builds on main, so that a work's first fast run starts
# from it: the test programs that need no mutant, and the reference Lua. It
# runs no test.
test-programs: $(E2E_TEST) hosts-vm-programs hosts-lib reference-lua

hosts-lib: $(PIN) $(WHITEFOOTC) FORCE
	@$(BUILD_PROGRAM) --graph $(ROOT)/tests/halo-lib/modules.wfg --entry run -o $(HOSTS)/lib-run
	@$(BUILD_PROGRAM) --graph $(ROOT)/tests/halo-bench/modules.wfg --entry bench -o $(HOSTS)/bench

# The JSON package against the runner's independent Python oracle
# (tests/json), on generated documents and number texts.
JSON_SAMPLES ?= 20
json: $(PIN) $(WHITEFOOTC) FORCE
	@mkdir -p $(BUILD)/json
	@cd $(ROOT) && $(PY) -B tests/json/run.py --compiler $(WHITEFOOTC) --incremental \
		--binary $(BUILD)/json/check --build --samples $(JSON_SAMPLES)

# Redis 7.2.16's bundled Lua, built from its verified source with Redis's own
# deps Makefile, is the reference of the number and MessagePack comparisons.
REFERENCE_LUA := $(BUILD)/redis/redis-7.2.16/deps/lua/src
reference-lua:
	@sh $(ROOT)/tests/halo-oracle/fetch-redis.sh $(BUILD)/redis

# The number library (lib/halo/number) against the reference Lua's tostring,
# tonumber, ^, math.fmod, floor and ceil (tests/halo-number).
NUMBER_SAMPLES ?= 100
NUMBER_EXAMPLES ?= 8
number: $(PIN) $(WHITEFOOTC) reference-lua FORCE
	@cd $(ROOT) && $(PY) -B tests/halo-number/compare.py --compiler $(WHITEFOOTC) \
		--incremental --lua $(REFERENCE_LUA)/lua --samples $(NUMBER_SAMPLES) --examples $(NUMBER_EXAMPLES)

# The MessagePack package against Redis's cmsgpack built with the reference
# Lua (tests/msgpack); its scratch must be outside the
# repository.
MSGPACK_GENERATED ?= 0
MSGPACK_SCRATCH ?= $(or $(TMPDIR),/tmp)/halo-msgpack-check
msgpack: $(PIN) $(WHITEFOOTC) reference-lua FORCE
	@cd $(ROOT) && $(PY) -B tests/msgpack/run.py --compiler $(WHITEFOOTC) --incremental \
		--redis-src $(REFERENCE_LUA) --lua-lib $(REFERENCE_LUA)/liblua.a \
		--scratch $(MSGPACK_SCRATCH) --generated $(MSGPACK_GENERATED)

# How the test programs are built (tests/build-program.py), read from the
# command line it gives a stand-in compiler: function fragments where a cache
# is kept, the whole program where none is. It runs no compiler: no other
# check notices a check before a merge that built in fragments.
build-flags:
	@$(PY) -B -m unittest discover -s $(ROOT)/tests -p 'test_build_program.py'

# The design skill's own tests, then the lint of every live tree of the older
# form. None is left since the tree moved to design/decisions/, so both
# targets print "no live tree" and pass; design/log.md stays as the record of
# the older tree's changes.
design-lint:
	@$(PY) -B -m unittest discover -s $(ROOT)/design/skill -p 'test_lint.py'
	@$(if $(DESIGN_TREES),$(PY) -B $(ROOT)/design/skill/lint.py --root $(ROOT)/design --trees $(DESIGN_TREES) --base "$(DESIGN_REVIEW_BASE)",echo "design lint: no live tree")

design-ready:
	@$(if $(DESIGN_TREES),$(PY) -B $(ROOT)/design/skill/lint.py --root $(ROOT)/design --trees $(DESIGN_TREES) --base "$(DESIGN_REVIEW_BASE)" --require-approval,echo "design ready: no live tree")

FORCE:
