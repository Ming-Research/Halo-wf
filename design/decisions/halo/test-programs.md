# Test programs

How Halo's test programs are built: the programs that run the oracle, the collector controls and the research hosts.

### decision test-programs-are-built-in-function-fragments-where-a-cache-is-kept
Halo's test programs are built in function fragments where a compiler cache is kept, as the fast runs keep one; the released program and the full check's test programs are built whole.
- replaced: The cached whole-program build of test programs was on main; the owner changed it, because a one-line edit then rebuilds faster, though a cold build is slower (Halo 65 s to 101 s) and a processor-bound case 18% to 21% slower (data: `research/experiments/halo-test-fragments/RESULTS.md`).
- rejected: an agent proposed building every test program in function fragments, the full check's too; the owner rejected it, because the released program is built whole, so the check before a merge still runs the whole-built test programs.
