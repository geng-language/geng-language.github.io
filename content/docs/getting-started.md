+++
title = "Getting started"
description = "Install Geng and write your first program."
weight = 10
+++

> [!NOTE]
> Geng has not been released, and there is no installer yet. This page
> shows what a first program looks like with the compiler as it stands.
> See [Status and roadmap](@/docs/status.md).

## Installation

Not yet available.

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

This needs a C compiler: clang on your `PATH`, or the one the `GENG_CC`
environment variable names. `geng run Main` builds the executable and runs
it, and `geng make Main` builds it with optimizations on.

## Next steps

- New to custom types and pattern matching? Read
  [Geng's type system](@/docs/type-system.md).
- Coming from Elm or Gren? Read
  [Geng for Elm and Gren programmers](@/docs/coming-from-elm-gren.md).
