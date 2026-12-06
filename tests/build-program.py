#!/usr/bin/env python3
"""Builds one Whitefoot program of a graph, and only when what it is built from has changed.

    build-program.py --compiler WHITEFOOTC --graph DIR/modules.wfg --entry ENTRY -o OUTPUT [--cache DIR]

What a program is built from is the compiler (its bytes and, where WHITEFOOT_LANGUAGE names one, its language
package), the graph's directory and every package directory the graph names, followed through their own
modules.wfg, the entry, and the build's mode. The script hashes the bytes and relative paths of all of them. Where
OUTPUT is there and OUTPUT.inputs holds the same digest, the program is up to date and nothing is compiled.
Otherwise it runs the compiler from the graph's directory, as the Makefile always has, and writes the digest once
the build has passed.

The mode is the one rule of how a test program is built. Without a cache the compiler builds the whole program,
as the released program is built. With `--cache DIR` it builds in function fragments (`--fragments function`),
each compiled alone and kept in the cache by its content, so that a one-line edit compiles only the fragments it
changes, and asks for the compiler's report (`--report`). The script prints one line of that report: the
fragments, how many were compiled and how many reused (none reused is a cold build), the phases' milliseconds and
the cache directory's size. The Makefile gives a cache only where WHITEFOOT_CACHE is set, as the fast workflow
sets it; the full check sets none and so builds whole.

The digest is of content, not of file times: a fast run's build directory is kept per work and reached from any
runner's checkout, whose file times say nothing about what the program was built from.
"""

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path

PACKAGE = re.compile(r'^\s*package\s+\w+\s*=\s*"([^"]+)"\s*;', re.MULTILINE)


def package_dirs(graph):
    """The graph's directory and every package directory it reaches, each once."""
    seen = []
    pending = [graph.parent.resolve()]
    while pending:
        folder = pending.pop()
        if folder in seen:
            continue
        seen.append(folder)
        modules = folder / 'modules.wfg'
        if modules.is_file():
            for path in PACKAGE.findall(modules.read_text(encoding='utf-8')):
                pending.append((folder / path).resolve())
    return sorted(seen)


def hash_tree(digest, label, folder):
    for path in sorted(p for p in folder.rglob('*') if p.is_file()):
        digest.update(f'{label}/{path.relative_to(folder).as_posix()}'.encode() + b'\0')
        digest.update(path.read_bytes() + b'\0')


def build_mode(cache):
    """How the program is built: in function fragments where a cache is kept, whole otherwise."""
    return 'fragments=function' if cache else 'whole'


def inputs_digest(compiler, graph, entry, mode):
    digest = hashlib.sha256()
    digest.update(b'entry\0' + entry.encode() + b'\0')
    digest.update(b'mode\0' + mode.encode() + b'\0')
    digest.update(b'compiler\0' + compiler.read_bytes() + b'\0')
    language = os.environ.get('WHITEFOOT_LANGUAGE')
    if language and Path(language).is_dir():
        hash_tree(digest, 'language', Path(language))
    base = graph.parent.resolve()
    for folder in package_dirs(graph):
        hash_tree(digest, os.path.relpath(folder, base), folder)
    return digest.hexdigest()


def cache_mebibytes(cache):
    return sum(path.stat().st_size for path in cache.rglob('*') if path.is_file()) / (1 << 20)


def report_line(name, report, cache):
    """One line of the compiler's report: what was compiled, what was reused, the phases and the cache's size."""
    build = report['build']
    compiled, reused = build['objects_compiled'], build['objects_reused']
    return (f"{name}: {build['fragments']} fragments, {compiled} compiled, {reused} reused "
            f"({'cold' if reused == 0 else 'warm'}), front end {build['front_end_ms']:.0f} ms, "
            f"compile {build['compile_ms']:.0f} ms, link {build['link_ms']:.0f} ms, "
            f"cache {cache_mebibytes(cache):.1f} MiB")


def split_report(text):
    """The compiler's output without its report line, and the report, which is None where there is none."""
    kept, report = [], None
    for line in text.splitlines():
        if line.startswith('{"build":'):
            try:
                report = json.loads(line)
                continue
            except ValueError:
                pass
        kept.append(line)
    return kept, report


def main():
    parser = argparse.ArgumentParser(description='Build a Whitefoot program when its inputs changed.')
    parser.add_argument('--compiler', type=Path, required=True)
    parser.add_argument('--graph', type=Path, required=True, help="the graph's modules.wfg")
    parser.add_argument('--entry', required=True)
    parser.add_argument('-o', dest='output', type=Path, required=True)
    parser.add_argument('--cache', type=Path, help='the compiler cache; none builds without one')
    args = parser.parse_args()

    graph = args.graph.resolve()
    output = args.output.resolve()
    stamp = output.with_name(output.name + '.inputs')
    mode = build_mode(args.cache)
    digest = inputs_digest(args.compiler.resolve(), graph, args.entry, mode)
    if output.is_file() and stamp.is_file() and stamp.read_text(encoding='ascii').strip() == digest:
        print(f'{output.name}: up to date, its inputs are unchanged', flush=True)
        return 0

    stamp.unlink(missing_ok=True)
    output.parent.mkdir(parents=True, exist_ok=True)
    command = [str(args.compiler.resolve()), '--graph', graph.name, '--entry', args.entry, '-o', str(output)]
    if args.cache:
        args.cache.mkdir(parents=True, exist_ok=True)
        command += ['--cache', str(args.cache.resolve()), '--fragments', 'function', '--report']
    built = subprocess.run(command, cwd=graph.parent, stdout=subprocess.PIPE, text=True)
    lines, report = split_report(built.stdout)
    for line in lines:
        print(line, flush=True)
    if built.returncode != 0:
        return built.returncode
    if args.cache:
        if report is None:
            print(f'{output.name}: the compiler gave no report of its build', flush=True)
        else:
            print(report_line(output.name, report, args.cache.resolve()), flush=True)
    stamp.write_text(digest + '\n', encoding='ascii')
    return 0


if __name__ == '__main__':
    sys.exit(main())
