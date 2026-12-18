+++
title = "Tooling"
description = "The geng command, project files, modules and packages."
weight = 50
+++

> [!NOTE]
> Command names and options may still change: a full review of them is
> on the [roadmap](@/docs/status.md#roadmap).

## The `geng` command

One program does everything:

| Command | What it does |
|---|---|
| `geng make <Module>` | compile a program whose `main` is in `<Module>` |
| `geng run <Module> [-- <args>]` | compile and run it, with the arguments after `--` |
| `geng test [<pattern>]` | build and run the project's tests, on its target, or those whose `Suite / group / test` name a glob matches |
| `geng report proofs <Module>` | report what the compiler proved about the program, and every fallback that can run ([case study](@/docs/proofs-report.md)) |
| `geng simulate <Module>` | run the module's simulations on a simulated world, every order of their events, then seeds |
| `geng release <Module>` | build an OTP release (BEAM only) |
| `geng profile <Module>` | build a native program and report where its instructions go, by line |
| `geng report decisions <dir> <dir>` | compare what the compiler decided in two native builds made with `--debug-info` |
| `geng fmt` | format source files |
| `geng generate docs` | write a package's documentation to `docs.json`, and with `--html DIR` as web pages: a page per module with its markdown beside it, linked to every package documented into the same directory, with one search |
| `geng generate protobuf` | generate Geng modules from `.proto` files |
| `geng generate ast` | write each module's syntax tree, with positions and comments, as a line of JSON, for other tools to read |
| `geng doc <name>` | show the documentation of a package, module or name the project can reach |
| `geng help <topic>` | print a page of the built-in guide; `geng help --llm` is what a language model should read first |
| `geng init` | create a project |
| `geng paths` | print the paths the compiler uses: its backend, its cache and the project |
| `geng cache clean` | empty the compiler's cache; a build also removes what has not been used for 30 days, or for `GENG_CACHE_KEEP_DAYS` days |
| `geng package ...` | install, uninstall, list outdated and upgrade dependencies; validate a package and preview its documentation in a browser; compare two versions' interfaces (`diff`) and choose the next version number (`bump`) |

Every command takes `--help`. A command `geng` does not know is answered with
the ones it may have meant: `geng docs` names `geng doc` and `geng generate docs`.

`geng make` takes `--optimize` for a release build, which also refuses any
use of `Debug`. On the native target, `--debug-info` keeps the generated C
and compiles it for gdb, perf and gcov; on the beam target it compiles the
modules with `+debug_info`, for Concuerror, dialyzer and the debugger. Its
other options:

- `--platform=windows` cross-builds a native program for Windows, with
  mingw-w64's clang;
- `--profile-generate`, then `--profile-use=<profile>`, build a native
  program with profile-guided optimization, trained on the runs of the first
  build; both need clang;
- `--simulate` builds JavaScript whose effects run on a simulated clock, as
  `geng simulate` does;
- `--sourcemaps` adds source maps to JavaScript;
- `--report=json` gives errors as JSON, for an editor.

`geng test` takes `--fuzz=<count>` and `--seed=<seed>` for fuzz tests,
`--list` to list the tests without running them, `--verbose` for a line a
test, and `--json` and `--junit-xml=<file>` for CI. In a workspace, `geng
make` and `geng test` take `--member=<dir>` to name one member.

There is no REPL.

## Project file: `geng.toml`

An application:

```toml
[application]
geng = "0.1.0 <= v"
runtime = "node"

[dependencies]
"github.com/someone/textdiff" = "0.1.0 <= v < 0.2.0"
```

A package:

```toml
[package]
name = "github.com/you/project-core"
version = "0.1.0"
summary = "The rules of the game, with no effects."
license = "ISC"
geng = "0.1.0 <= v"

[platform]
runtime = "any"

[modules]
exposed = ["Game", "Game.Board"]
```

`runtime` and `target` are described in
[Platforms and targets](@/docs/platforms.md). Source files end in `.geng` and
live under `src/`.

## Packages

- **A package is identified by a URL path**, such as
  `github.com/you/project-core` or `git.example.com/team/pkg`.
- **There is no registry.** Packages are fetched directly from git, so
  private packages on an internal server work the same way as public ones.
- **Versions are resolved by minimal version selection**, as in Go: the
  build uses the oldest version that satisfies every requirement.
- **`geng.lock` pins exact commits.** A build with a lock file does not
  contact git, and a tag that has moved since it was locked is refused.
- **The standard packages come with the toolchain** (`core`, `node`,
  `browser`, `os`, `test`, `url` and the rest) and are never listed as
  dependencies: importing one of their modules is enough.
- A `[sources]` table can point a package at a local path or another git
  location, for development. How to lay out a repository of several
  packages is in [Arranging a repository](@/docs/repositories.md).
- How a package's repository is found, how your own
  `~/.config/geng/config.toml` and `~/.gitconfig` change that, and how to
  publish a package is in [Where packages come from](@/docs/packages.md),
  and in `geng help packages`.

## Formatter

`geng fmt` formats every file in the project, a package's `tests/` too, and
at a workspace's root every member's; `geng fmt <paths>` formats those files
and directories, and `geng fmt --check` changes nothing and fails if any file is
unformatted, for CI.

It has no options. Where a construct can be written on one line or across
several (a record, an array, a list of arguments), it keeps your choice, and
normalizes everything else. The compiler does not require formatted code.

## Protobuf

`geng generate protobuf` reads proto3 files and generates one Geng module per
`.proto` file, with a decoder, an encoder and a default value for each
message. Protobuf's integer types map directly to Geng's: `int32` is `Int`,
`int64` is `Int64`, `uint32` is `UInt32`, and `uint64` is `UInt64`. The naming
rules are part of the language specification, so every project generates the
same names.

## Editor support

Syntax highlighting for Vim and Neovim is in the compiler's repository, in
[`tools/vim`](https://github.com/geng-language/geng/tree/main/tools/vim): link
the directory into a package directory, as its README says. There is no
language server yet.

For writing editor tools, `geng make --report=json` gives errors as JSON, and
`geng generate ast` the syntax tree of each module; `geng help ast` describes
the tree.
