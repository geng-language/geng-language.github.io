+++
title = "Status and roadmap"
description = "What works today, what is planned, and what may change."
weight = 90
+++

## Current status

Geng's first release,
[0.1.0](https://github.com/geng-language/geng/releases/tag/v0.1.0), is out: an
alpha. The language design is settled. The compiler builds programs for
JavaScript, for the Erlang virtual machine (the BEAM), and as native
executables and shared libraries. The compiler runs on Linux on x86-64,
and builds native programs for Linux and for Windows. The release is a
binary tarball for Linux on x86-64 and the same toolchain as source; there
is no installer yet.

Two large applications are written in Geng and published: the
[puritty](https://github.com/gilramir/puritty) terminal emulator, a native
program, and the
[Story Point Saloon](https://github.com/gilramir/story-point-saloon), a web
application with its server on the BEAM and its front end in the browser.
Being an alpha, 0.1.0's standard library, command names and options may
still change: until 1.0, a minor release (0.2, 0.3, …) may break programs,
and its notes list each break with what to change.

## What works

| Area | Status |
|---|---|
| Parser and type checker, including classes | Built |
| Typed intermediate representation (Core) shared by every backend | Built |
| JavaScript backend (browser and Node.js) | Built |
| BEAM backend, including OTP applications, supervision and releases | Built |
| Native backend: executables, and shared libraries called from C, Go and Python | Built, for Linux on x86-64 |
| Native programs for Windows | Built, from Linux with a cross compiler; the compiler itself does not run on Windows |
| Native on macOS | Planned |
| WebAssembly (WasmGC) backend | Planned |
| JVM backend | Planned |
| [Refinement types](@/docs/intro-to-refinement-types.md) | Built, on every target; `geng package` gives a changed refinement its semver magnitude |
| [Affine builders](@/docs/builders.md) | Built: checked on every build and every target; `geng generate docs` and `geng package` report what each function does with its arguments |
| `geng fmt` | Built |
| `geng test` | Built, on every target |
| [`geng report proofs`](@/docs/proofs-report.md): what the compiler proved, and every fallback that can run | Built |
| [`geng simulate`](@/docs/simulation.md): a whole program on a simulated clock, file system and child processes | Built, on JavaScript, as the standard package `simulation` |
| `geng doc` and `geng help`: documentation and a guide in the terminal | Built |
| [Workspaces](@/docs/repositories.md): several packages and programs in one repository | Built |
| [`Geng.Explore`](@/docs/explore.md): every order of a state machine's steps, in a test | Built, as the separate package `github.com/geng-language/explore` |
| `geng generate protobuf` | Built |
| Package manager (git-based, no registry) | Built; `explore`, `geng-i18next` and `geng-diff` are published at 0.1.0 |
| REPL | None, by design |

Every backend is checked against the same conformance suite: a set of
programs whose expected output is written by hand from the specification.
Today every case in it runs on JavaScript, the BEAM and native code, and the
few places where they differ are recorded with their reasons.

## Roadmap

**0.1.0** is released: the compiler and the standard library, as a binary
tarball for Linux on x86-64, from `geng-language/geng`. Its
[release notes](https://github.com/geng-language/geng/releases/tag/v0.1.0)
say what it holds, its known limits and what is planned for 0.2. See [Getting started](@/docs/getting-started.md#installation)
for what a machine needs beside it.

After that, planned, in no set order:

- **Structured concurrency**, where every concurrent task runs inside a
  scope that waits for it.
- **One application built for several runtimes.**
- **A full review of the `geng` command's** names and options.
- **`geng coverage`**: what a program's tests ran, joined with
  `geng report proofs` to show the fallbacks that can run and that no test
  reaches.
- **The compiler written in Geng.** Its front end is Geng today, and its
  backend Haskell.
- **The toolchain on Windows.** Today it runs on Linux and builds native
  programs for Windows from there.
- **Native programs for macOS.**
- **WebAssembly**, using WasmGC so the browser owns the heap.
- **The JVM.**

## Standard library

The standard library ships with the toolchain, and from 0.1.0 it carries
the toolchain's version. A manifest never lists it: importing one of its
modules is enough. It holds:

- `core`
- the platforms: `node`, `browser`, `beam` and `os`
- `web-streams`, `url`, `crypto`, `log` and `protobuf`
- `toml` and `civil-time`
- `argparse`, for a program's command line, with a runner for node, one
  for native programs and one for the BEAM
- `test`, with a test runner for each platform, and `simulation`, for
  `geng simulate`
- `compiler`, `format` and `compiler-node`, for programs that read
  and write Geng source

Other packages, such as `explore`, have versions of their own and are
listed in a manifest like any dependency. Its documentation is on the web
at [packages.geng-lang.org](https://packages.geng-lang.org/), one set per
toolchain version, and `geng doc` shows any standard module or name in the
terminal: `geng doc Array.map`, or `geng doc --search WORD` to find one.

## What may change

- **Structured concurrency.** A concurrency package, where every concurrent
  task runs inside a scope that waits for it, is designed but not built.
  It is on the roadmap. Until then, `core` has an interim `Process.spawn`.
- **The command-line tool.** A full review of command names and options is
  on the roadmap.
- **Refinement types.** A record's rule is written on its fields or over the
  whole record, and is a type invariant that goes anywhere a type does; a
  refined type alias cannot take a value as a parameter. Integers of every
  size (including `BigInt`), `Bool`s, a record's fields of those types,
  the elements of an `Array`, `Dict` or `Set`, and sizes can be refined,
  and a rule may use `modBy`, `divFloor` and `remainderBy`. Patterns are
  facts, a condition can say whether a `Maybe` is a `Just` (`Maybe.isJust`)
  or a `Result` is `Ok` (`Result.isOk`), and a program can define measures
  of its own (`@measure`), but not yet recursive ones, such as a tree's
  size. `geng package diff` does not yet see a change to a measure's body.
- **Affine types.** An `@affine` type cannot have `@derive(…)`, and whether
  `Array.map` should hand each builder on instead of lending it is still
  open.
- **Class declarations.** Only the packages that ship with the toolchain
  can declare classes and instances. Opening this to all code is possible
  later.
