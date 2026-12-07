# Gate tests

This directory holds the runners, hosts and recorded oracle that `make check`
depends on, including the collector controls and codec comparisons. `research/`
holds experiments, measurements and their records; its recording and measurement
scripts use the shared test hosts and oracle here.

The test programs are built by [build-program.py](build-program.py): in function
fragments where a compiler cache is kept (the fast runs), whole where none is
(the full check), as the released program is built. `make build-flags` checks
that rule against a stand-in compiler.
