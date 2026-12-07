"""The build rule of tests/build-program.py, checked with a stand-in compiler (the test `build-flags`).

A test program is built in function fragments where a compiler cache is kept and whole where none is, so that the
full check, which keeps no cache, still runs the whole-built programs the release is made of. Both builds of the
oracle pass its checks, so none of them would notice a full check built in fragments; this test reads the command
line the compiler is given. The stand-in records its arguments, writes the output file and prints a report line
like the compiler's `--report`; no real compiler runs.
"""

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent / 'build-program.py'

def report(reused):
    return {'build': {'module_reused': None, 'front_end_ms': 12.0, 'analyses_reused': 0, 'analyses_recorded': 3,
                    'fragments': 40, 'fragment_text_bytes': 1000, 'split_ms': 1.0, 'objects_compiled': 40 - reused,
                    'objects_reused': reused, 'compile_ms': 80.0, 'link_ms': 20.0}, 'toolchain_facts': None}

COMPILER = '''#!{python}
import json, os, sys
with open(os.environ['STAND_IN_LOG'], 'a') as log:
    log.write(json.dumps(sys.argv[1:]) + '\\n')
open(sys.argv[sys.argv.index('-o') + 1], 'w').write('program')
print('a line of the compiler')
if '--report' in sys.argv:
    print({report!r})
'''


class BuildProgram(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory(prefix='build-flags-')
        self.root = Path(self.directory.name)
        self.addCleanup(self.directory.cleanup)
        self.compiler = self.root / 'compiler'
        self.stand_in(reused=38)
        (self.root / 'graph').mkdir()
        (self.root / 'graph' / 'modules.wfg').write_text('')
        self.log = self.root / 'invocations'
        self.cache = self.root / 'cache'

    def stand_in(self, reused):
        self.compiler.write_text(COMPILER.format(python=sys.executable, report=json.dumps(report(reused))))
        self.compiler.chmod(0o755)

    def build(self, *, cache, entry='test', output='program'):
        command = [sys.executable, '-B', str(SCRIPT), '--compiler', str(self.compiler),
                   '--graph', str(self.root / 'graph' / 'modules.wfg'), '--entry', entry,
                   '-o', str(self.root / output)]
        if cache:
            command += ['--cache', str(self.cache)]
        done = subprocess.run(command, capture_output=True, text=True, env={**os.environ, 'STAND_IN_LOG': str(self.log)})
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        return done.stdout

    def invocations(self):
        if not self.log.is_file():
            return []
        return [json.loads(line) for line in self.log.read_text().splitlines()]

    def test_a_cache_builds_in_function_fragments_with_a_report(self):
        self.build(cache=True)
        [arguments] = self.invocations()
        self.assertIn('--fragments', arguments)
        at = arguments.index('--fragments')
        self.assertEqual(arguments[at + 1], 'function')
        self.assertIn('--report', arguments)
        self.assertEqual(arguments[arguments.index('--cache') + 1], str(self.cache.resolve()))
        self.assertNotIn('--full-lto', arguments)

    def test_without_a_cache_the_program_is_built_whole(self):
        out = self.build(cache=False)
        [arguments] = self.invocations()
        for flag in ('--fragments', '--report', '--cache'):
            self.assertNotIn(flag, arguments)
        self.assertNotIn('"build"', out)
        self.assertIn('a line of the compiler', out)

    def test_the_report_is_printed_as_one_line_and_the_compilers_own_line_stays(self):
        out = self.build(cache=True).splitlines()
        self.assertIn('a line of the compiler', out)
        [summary] = [line for line in out if line.startswith('program: 40 fragments')]
        self.assertIn('2 compiled, 38 reused (warm)', summary)
        self.assertIn('compile 80 ms', summary)
        self.assertIn('MiB', summary)
        self.assertFalse(any(line.startswith('{"build"') for line in out))

    def test_no_reused_object_is_a_cold_build(self):
        self.stand_in(reused=0)
        self.assertIn('(cold)', self.build(cache=True))

    def test_a_program_built_in_one_mode_is_not_up_to_date_for_the_other(self):
        self.build(cache=False)
        self.build(cache=True)
        self.assertEqual(len(self.invocations()), 2)
        self.assertIn('up to date', self.build(cache=True))
        self.assertEqual(len(self.invocations()), 2)
        self.build(cache=False)
        self.assertEqual(len(self.invocations()), 3)


if __name__ == '__main__':
    unittest.main()
