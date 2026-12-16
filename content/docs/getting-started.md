+++
title = "Getting started"
description = "Install Geng and write your first program."
weight = 10
+++

> [!NOTE]
> Geng 0.1.0, the first release, is not out yet. This page describes it as
> it will ship. See [Status and roadmap](@/docs/status.md).

## Installation

Geng is a binary tarball for Linux on x86-64,
`geng-0.1.0-linux-x64.tar.xz`. Unpack it anywhere and put its `bin/` on
your `PATH`:

```sh
tar -xJf geng-0.1.0-linux-x64.tar.xz
export PATH="$PWD/geng-0.1.0/bin:$PATH"
geng --help
```

It runs on Ubuntu 24.04 and on RHEL or AlmaLinux 8 and 9, which are tested,
and on other distributions with glibc 2.28 or later.

### What else you need

The tarball holds the compiler and the standard library. It does not hold
Node.js, a C compiler or Erlang: which of those you need depends on what
you build.

| To build | You need |
|---|---|
| anything: the compiler itself runs on Node.js | **Node.js 22 or later** |
| programs for Node.js or the browser | nothing more |
| native programs for Linux | **a C compiler**: the first of `clang`, `gcc` and `cc` on your `PATH`, or the one the `GENG_CC` environment variable names. clang is the default, and gcc is tested too. |
| native programs for Windows | **mingw-w64's clang**, `x86_64-w64-mingw32-clang`, and its runtime for the UCRT; the build runs on Linux |
| programs for the BEAM | **Erlang/OTP 27, version 27.3.4.3 or later** |

On Ubuntu or Debian, `apt install clang` (or `gcc`) gives you a C
compiler; on RHEL, AlmaLinux or Fedora, `dnf install clang` (or `gcc`).
Node.js 22 is at [nodejs.org](https://nodejs.org/), or from your
distribution if it is new enough.

Distributions package an older Erlang than the BEAM target needs: Ubuntu
24.04 has OTP 25. Install OTP 27 with [kerl](https://github.com/kerl/kerl)
or [asdf](https://github.com/asdf-vm/asdf-erlang), or from
[Erlang Solutions' packages](https://www.erlang-solutions.com/downloads/).

### Building from source

`geng-0.1.0-src.tar.gz` is the same toolchain as source, and builds with no
network. Beside what is listed above, it needs GHC 9.10 and cabal 3.12 (from
[ghcup](https://www.haskell.org/ghcup/)), and the development files of GMP,
libffi and ncurses:

```sh
tar -xzf geng-0.1.0-src.tar.gz
cd geng-0.1.0-src
./build.sh
./build.sh install $HOME/.local
./build.sh check $HOME/.local
```

`check` builds a small program for Node.js and natively, and runs it. Half
the compiler is written in Geng, so the tarball carries a built copy of
that half to start from; the build makes it again twice and refuses the
result unless the two agree byte for byte. The tarball's `README.md` says
more.

## Your first program

A Geng application is a directory with a `geng.toml` file and a `src/`
directory. In an empty directory, `geng init --platform=node` writes both,
and a program to start from. The manifest says which runtime the program is
built for:

```toml
[application]
geng = "0.1.0 <= v"
runtime = "node"
source-directories = ["src"]

[dependencies]
```

`geng init` with no flag starts a browser application; `--platform=os`
starts a native program, `--platform=beam` one for the BEAM, and `--package`
a package instead.

The program it writes is `src/Main.geng`:

```geng
module Main exposing (main)

import Console
import Task exposing (Task)


main : Task Never {}
main =
    Console.write "Hello from Geng\n"
```

Then build and run it:

```sh
geng run Main
```

`main` is a `Task`: a description of work for the runtime to do. `Never` as
its error type means every error must be handled before it reaches `main`,
and `{}` means it produces no value. The program ends when `main` finishes.

## Running on the BEAM

The same program runs on the Erlang virtual machine. Change the manifest:

```toml
[application]
geng = "0.1.0 <= v"
runtime = "beam"
target = "beam"
```

and run `geng run Main` again. On the BEAM, `geng make` builds an OTP
application and an escript. `geng init --platform=beam` starts a project this
way, and gives it the `name`, the directory's, and `version = "0.1.0"` that
`geng release` needs to build an OTP release.

## Running natively

To build a Linux executable, change the manifest again:

```toml
[application]
geng = "0.1.0 <= v"
runtime = "os"
target = "native"
```

This needs a C compiler, as [above](#what-else-you-need). `geng run Main` builds the executable and runs
it, and `geng make Main` builds it with optimizations on.

## Next steps

- New to custom types and pattern matching? Read
  [Geng's type system](@/docs/type-system.md).
- Coming from Elm or Gren? Read
  [Geng for Elm and Gren programmers](@/docs/coming-from-elm-gren.md).
