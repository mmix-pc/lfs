"""Assemble an isolated SDK and declared dependency view for one package build."""
import argparse
import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess


def metadata(project):
    env = os.environ.copy()
    for key in ('MAKEFLAGS', 'MFLAGS', 'MAKEOVERRIDES'):
        env.pop(key, None)
    result = subprocess.run(
        ['make', '--no-print-directory', '-s', '-C', str(project),
         '-f', 'scripts/make/package-deps.mk', '.package-dependencies'],
        env=env, check=True, text=True, stdout=subprocess.PIPE)
    return {row[0]: row[1:] for row in
            (line.split('\t') for line in result.stdout.splitlines())}


def closure(packages, roots, column):
    ordered, active = [], set()

    def visit(name):
        if name in active:
            raise ValueError(f'dependency cycle at {name}')
        if name in ordered:
            return
        if name not in packages:
            raise ValueError(f'unknown dependency: {name}')
        active.add(name)
        for dep in packages[name][column].split():
            visit(dep)
        active.remove(name)
        ordered.append(name)

    for name in roots:
        visit(name)
    return ordered


def assemble(destination, providers, target, overrides=None):
    overrides = overrides or {}
    owners = {}
    destination.mkdir()

    def copy(source, relative, provider):
        dest = destination / relative
        if source.is_symlink():
            link = os.readlink(source)
            if target and link.startswith('/'):
                link = os.path.relpath(destination / link.lstrip('/'), dest.parent)
            if target and not (dest.parent / link).resolve().is_relative_to(destination):
                raise ValueError(f'invalid sysroot link: {dest}')
            kind, value = 'link', link
        elif source.is_dir():
            kind, value = 'directory', None
        elif source.is_file():
            kind, value = 'file', None
        else:
            raise ValueError(f'unsupported dependency entry: {source}')
        if dest.exists() or dest.is_symlink():
            identical = (kind == 'directory' and dest.is_dir() and not dest.is_symlink()
                         or kind == 'link' and dest.is_symlink() and os.readlink(dest) == value
                         or kind == 'file' and dest.is_file() and not dest.is_symlink()
                         and source.stat().st_mode == dest.stat().st_mode
                         and source.read_bytes() == dest.read_bytes())
            if (not identical and owners.get(str(relative)) == ['sdk']
                    and str(relative) in overrides.get(provider, ())):
                if kind != 'file' or dest.is_symlink() or not dest.is_file():
                    raise ValueError(f'SDK replacement must be a regular file: {relative}')
                dest.unlink()
                shutil.copy2(source, dest)
                identical = True
            if not identical:
                raise ValueError(f'conflicting {relative}: {owners.get(str(relative), ['parent directory'])} and {provider}')
        else:
            dest.parent.mkdir(parents=True, exist_ok=True)
            if kind == 'directory':
                dest.mkdir()
            elif kind == 'link':
                dest.symlink_to(value)
            else:
                shutil.copy2(source, dest)
        owners.setdefault(str(relative), []).append(provider)
        if kind == 'directory':
            for child in sorted(source.iterdir()):
                if target and child.suffix == '.la':
                    continue
                copy(child, relative / child.name, provider)

    for provider, stage, paths in providers:
        for relative in paths:
            if Path(relative).is_absolute() or '..' in Path(relative).parts:
                raise ValueError(f'invalid exported path: {relative}')
            source = stage / relative
            if source.exists() or source.is_symlink():
                copy(source, Path(relative), provider)
    if target:
        for relative in owners:
            path = destination / relative
            if path.is_symlink():
                resolved = path.resolve()
                if not resolved.is_relative_to(destination):
                    raise ValueError(f'invalid sysroot link: {path}')
    return owners


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('project', 'build', 'work', 'sdk', 'package'):
        parser.add_argument('--' + name, required=True)
    args = parser.parse_args()
    project, build, work, sdk = (Path(getattr(args, key)).resolve()
                                 for key in ('project', 'build', 'work', 'sdk'))
    packages = metadata(project)
    if args.package not in packages:
        raise ValueError(f'unknown package: {args.package}')
    if packages[args.package][3] != 'yes':
        return
    target = closure(packages, packages[args.package][0].split(), 0)
    replaced = {dep for name in target for dep in packages[name][2].split()}
    target = [name for name in target if name not in replaced]
    native = closure(packages, packages[args.package][1].split(), 1)
    exports = ('usr/include', 'usr/lib', 'lib', 'usr/share/pkgconfig', 'usr/share/cmake')
    sdk_root = (sdk / 'sysroots/mmix-unknown-linux').resolve(strict=True)
    providers = [('sdk', sdk_root, ('usr', 'lib'))]
    inputs = {}
    for name in target + native:
        stage = (build / 'packages' / name / 'stage').resolve(strict=True)
        inputs[name] = str(stage)
    for name in target:
        stage = Path(inputs[name])
        extra = tuple(packages[name][5].split())
        for relative in extra:
            if not (stage / relative).exists() and not (stage / relative).is_symlink():
                raise ValueError(f'missing exported path: {name}: {relative}')
        providers.append((name, stage, exports + extra))
    root = work / 'sysroot'
    owners = assemble(root, providers, True,
                      {name: packages[name][4].split() for name in target})
    host = work / 'native'
    assemble(host, [(name, Path(inputs[name]), ('.',)) for name in native], False)
    (host / 'bin').mkdir(exist_ok=True)
    compilers = {}
    for name in ('clang', 'clang++'):
        path = host / 'bin' / name
        if path.exists():
            raise ValueError(f'compiler wrapper collides with host tool: {path}')
        command = [str(sdk / 'bin' / name), '--no-default-config',
                   '--target=mmix-unknown-linux', '--sysroot=' + str(root), '-pthread']
        path.write_text('#!/usr/bin/env bash\nexec ' + shlex.join(command) + ' "$@"\n')
        path.chmod(0o755)
        compilers[name] = str(path)
    pkgconfig = shutil.which('pkg-config')
    if not pkgconfig:
        raise ValueError('host pkg-config is required')
    pcdirs = [str(root / p) for p in ('usr/lib/pkgconfig', 'usr/share/pkgconfig')]
    linkargs = ['-Wl,-rpath-link,' + str(root / p) for p in ('usr/lib', 'lib')]
    cross = ['[binaries]', f"c = {compilers['clang']!r}", f"cpp = {compilers['clang++']!r}",
             f"ar = {str(sdk / 'bin/llvm-ar')!r}", f"strip = {str(sdk / 'bin/llvm-strip')!r}",
             f"pkg-config = {pkgconfig!r}", '', '[host_machine]', "system = 'linux'",
             "cpu_family = 'mmix'", "cpu = 'mmix'", "endian = 'big'", '', '[properties]',
             'needs_exe_wrapper = true', f'sys_root = {str(root)!r}',
             f'pkg_config_libdir = {pcdirs!r}', '', '[built-in options]',
             f'c_link_args = {linkargs!r}', f'cpp_link_args = {linkargs!r}']
    (work / 'mmix.ini').write_text('\n'.join(cross) + '\n')
    cmake = ['set(CMAKE_SYSTEM_NAME Linux)', 'set(CMAKE_SYSTEM_PROCESSOR mmix)']
    for key, value in (('CMAKE_C_COMPILER', compilers['clang']),
                       ('CMAKE_CXX_COMPILER', compilers['clang++']),
                       ('CMAKE_SYSROOT', str(root)), ('CMAKE_FIND_ROOT_PATH', str(root))):
        cmake.append(f'set({key} [==[{value}]==])')
    for tool in ('ar', 'ranlib', 'nm', 'strip'):
        cmake.append(f'set(CMAKE_{tool.upper()} [==[{sdk / "bin" / ("llvm-" + tool)}]==])')
    for kind in ('EXE', 'SHARED', 'MODULE'):
        cmake.append(f'set(CMAKE_{kind}_LINKER_FLAGS_INIT [==[{shlex.join(linkargs)}]==])')
    for category, mode in (('PROGRAM', 'NEVER'), ('LIBRARY', 'ONLY'),
                           ('INCLUDE', 'ONLY'), ('PACKAGE', 'ONLY')):
        cmake.append(f'set(CMAKE_FIND_ROOT_PATH_MODE_{category} {mode})')
    (work / 'mmix.cmake').write_text('\n'.join(cmake) + '\n')
    (work / 'dependency-inputs.json').write_text(json.dumps(
        {'sdk': str(sdk), 'target': target, 'native': native, 'stages': inputs,
         'replaced': sorted(replaced),
         'sdk_overrides': {name: packages[name][4].split() for name in target
                           if packages[name][4]}, 'owners': owners}, indent=2) + '\n')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError) as error:
        raise SystemExit(str(error)) from error
