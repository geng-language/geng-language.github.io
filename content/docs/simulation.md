+++
title = "Simulating a program: geng simulate"
description = "Run a whole program on a simulated clock, file system and child processes, through every order its events can come in, and replay any failure exactly."
weight = 56
+++

[`Geng.Explore`](@/docs/explore.md) searches a state machine: one step
function that holds the whole state. Most programs aren't written that way.
They read files, start other programs and wait on timers, all inside
`Task`s, and their bugs live in the order those effects complete.
`geng simulate` runs that program as it is written, on a simulated world:
a virtual clock, a file system in memory, and stand-ins for the programs it
starts. Wherever two things could happen in either order, the run makes a
choice. The search tries the choices, and a failure comes with the exact
list of them, which replays it.

## Adding it

Simulations live in the package `github.com/geng-language/simulation`. Add
it to the `geng.toml` of the project that holds them:

```toml
[dependencies]
"github.com/geng-language/simulation" = "0.1.0 <= v < 0.2.0"
```

Nothing is published yet (see [Status](@/docs/status.md)). Until it is,
point `[sources]` at a checkout of Geng's repository, where the package is
`packages/simulation`:

```toml
[sources]
"github.com/geng-language/simulation" = { path = "../geng-lang/packages/simulation" }
```

## A first simulation: a lost update

Two tasks each read a count from a file, add one, and write it back. Each is
correct on its own:

```geng
module Main exposing (main)

import Bytes
import FileSystem
import FileSystem.Path as Path exposing (Path)
import Simulation
import Task exposing (Task)


counter : Path
counter =
    Path.fromPosixString "count.txt"


{-| Read the count, add one, and write it back. -}
bump : FileSystem.Permission -> Task FileSystem.Error {}
bump fs =
    FileSystem.readFile fs counter
        |> Task.map (\bytes -> Bytes.toString bytes |> Maybe.andThen String.toInt |> Maybe.withDefault 0)
        |> Task.andThen (\n -> FileSystem.writeFile fs (Bytes.fromString (String.fromInt (n + 1))) counter)
        |> Task.map (\_ -> {})


{-| Two bumps at once, from a count of zero. -}
twoBumps : FileSystem.Permission -> Task String {}
twoBumps fs =
    FileSystem.writeFile fs (Bytes.fromString "0") counter
        |> Task.andThen (\_ -> Task.concurrent [ bump fs, bump fs ])
        |> Task.andThen (\_ -> FileSystem.readFile fs counter)
        |> Task.mapError FileSystem.errorToString
        |> Task.andThen
            (\bytes ->
                when Bytes.toString bytes is
                    Just "2" ->
                        Task.succeed {}

                    other ->
                        Task.fail ("the count is " ++ Maybe.withDefault "not text" other ++ ", not 2")
            )


main : Task Never {}
main =
    FileSystem.initialize
        |> Task.andThen
            (\fs ->
                Simulation.run
                    [ Simulation.task "two bumps count two" (twoBumps fs) ]
            )
```

A simulation is a named task. It passes when the task succeeds, and fails
when the task fails, crashes, or stalls with nothing left to happen.

```
$ geng simulate Main
-- SIMULATION FAILED: two bumps count two

Found by the search, 0 departures from the first choice (run 1), and the task failed: the count is 1, not 2

Its events, in order:
         0 ms  FileSystem.writeFile "count.txt"
         0 ms  FileSystem.readFile "count.txt"  (one of 2 due)
         0 ms  FileSystem.readFile "count.txt"  (one of 2 due)
         0 ms  FileSystem.writeFile "count.txt"  (one of 2 due)
         0 ms  FileSystem.writeFile "count.txt"
         0 ms  FileSystem.readFile "count.txt"

Its choices are 0.0.0. To run it again:

  geng simulate Main --name="two bumps count two" --replay=0.0.0
```

Each line is an effect completing at its virtual time. "One of 2 due" marks
a choice: two events were ready at once, and the run took one of them. Here
both reads came before either write, so both tasks wrote 1. The last line
replays exactly this run, as often as you like, while you fix it.

On a real disk this race is rare, and a test that runs it a thousand times
may never see it. The simulation found it on its first run, because it treats
"both reads first" as a choice to make, not luck to wait for.

## How the search works

`geng simulate` builds the module with every effect replaced by its
simulation. Then it runs each simulation many times, each run from the
start:

1. **Every order, a few departures at a time.** First the run that takes
   the first option at every choice, then every run that departs from that
   once, then twice, and so on. The first failure this way departs the
   fewest times, so it is the shortest story to read. A simulation whose
   every run is covered says `passed, every path`.
2. **Then random seeds**, for the rest of its time.

`--budget=SECONDS` sets the time, 10 by default, shared among the
simulations. `--late=MS` lets a timer fire up to that many milliseconds
late, each lateness a choice; the default is 2, because exact timers hide
races. `--name` picks one simulation and `--replay` runs one list of
choices.

## What the world is made of

- **Time:** `Process.sleep`, timers, `Time.now`, and the order of tasks
  ready at once.
- **Files:** a file system in memory, with the home directory
  `/home/simulation`, the working directory `/home/simulation/work` and
  `/tmp`, all empty. Two tasks on one file interleave as they could on a
  disk, failures carry node's error codes and messages, and the order in
  which a directory lists its entries is a choice, because real file systems
  differ.
- **Streams, the console, entropy** and a fixed environment, so that a run
  repeats.
- **Child processes**, through stand-ins.

Only programs built to JavaScript are simulated: a `beam` or `native`
project is refused. HTTP, file watching and file ownership are not
simulated yet. A build that reaches an effect with no simulation is
refused, and names the file it needs.

## Stand-ins for the programs it starts

A simulation never starts a real program. `ChildProcess` runs a stand-in that
the simulation provides:

```geng
Simulation.task "the build reports a compiler error" build
    |> Simulation.withPrograms
        [ Simulation.program "cc"
            (\arguments ->
                { exitCode = 1
                , output = Bytes.empty
                , errors = Bytes.fromString "main.c:3: error\n"
                , milliseconds = 40
                }
            )
        ]
```

A stand-in's time is virtual, so which of two programs ends first is a
choice too. A program with no stand-in fails to start, as one that is not
installed does. There are four kinds of stand-in:

- `program`: from the arguments to how the program ends, as above.
- `programWithInput`: the same, also given everything written to the
  program's input.
- `programTask`: a task that does what the program would do to the
  simulated world, as a `git clone` writes a checkout.
- `programTalking`: a task given the child's streams, which reads a line
  and answers before the next, for a program that holds a conversation.

## Faults

```geng
Simulation.task "a save that fails keeps the last one" saveTwice
    |> Simulation.withFaults 1
```

With a budget of faults, every operation that can fail becomes a choice, and
the search tries runs with the fewest faults first. A fault leaves what the
real failure leaves. A `writeFile` that fails with `ENOSPC` has already
emptied the file, as node's does. A close that fails has still closed it. A
child may fail to start. `Simulation.noMoreFaults` ends the faults part way
through a run, so the task can go on to check that what a fault broke does
not break what comes after.

This is how Geng's own compiler found a bug. A build that failed while
writing `geng.lock` left the lock empty, and every later build refused to
read it. One fault was enough to find it. The lock is now written to a copy
and renamed into place, and the same simulation passes over 158,000 runs.

## Simulating a real program

The simulated file system can start with a host directory's files
(`Simulation.withFiles`), so a real project can be a simulation's input.
`Simulation.hostFiles` reads a host directory outside the simulated world,
where no fault reaches, for a stand-in's own data, and
`Simulation.withEnvironment` adds variables to the simulated environment,
which a child inherits. A stand-in can replay a recording of the real
program it stands in for. Geng's
compiler, itself a JavaScript program, is simulated this way from
`geng make`'s command line to its end, building for JavaScript, BEAM and
native. The compiler's backend, `erlc`,
`escript` and `clang` replay recordings of their real runs, and a recording
that no longer matches what the compiler sends fails the simulation. One of
these simulations checks that a refused build leaves the last good one in
place.

## Run for real

Built without `--simulate`, as `geng run` builds it, `Simulation.run` runs
each simulation once against the real world and says whether it passed. The
same module is a smoke test for real and a search under simulation.

`geng help simulation` has this guide in the terminal.
