# Fast checks

How Halo's fast check is timed and what it refuses: the tests an agent names to `run_tests`, which the engine's fast workflow runs.

### decision the-fast-check-holds-the-tests-alone-to-40-seconds
The fast check builds what the named tests run in a step of its own and holds the tests alone to 40 seconds together, by the engine's budget.
- rejected: an agent proposed counting the build in the budget, at 90 seconds; the owner rejected it, because 90 seconds is too far from a check that takes seconds.
- rejected: an agent proposed a hand-written list of tests the fast check refuses; the owner rejected it, because it repeats the engine's budget, is one more list to keep and needs the protected workflow changed.
