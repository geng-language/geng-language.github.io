+++
title = "Why Geng"
description = "What Geng checks before a program runs, and how: no crashes left unhandled, asserts proved at compile time, every order tried, and a report of what can still fall back."
weight = 5
+++

> “A craftsman who wants to do his work well must first sharpen his tools.”
>
> <span lang="zh-Hans">工欲善其事，必先利其器。</span>
>
> — Confucius <span lang="zh-Hans">孔子</span>, *Analects* <span lang="zh-Hans">论语</span>

Speed is easy to measure. Correctness is harder, and it matters more: a fast
program you can't trust is no use. Geng is a small, pure functional language
that moves many of the checks other languages make at run time into the
compiler, so more of a program is checked *before* it runs, not *while* it
runs. That matters even more now that
LLMs write much of our code.

## Correct by construction

There is no `NULL` pointer, no exception to forget, and no case left unhandled. If a
Geng program compiles, those crashes cannot happen.

```geng
type Shape
    = Circle Float
    | Rectangle { width : Float, height : Float }


area : Shape -> Float
area shape =
    when shape is
        Circle radius ->
            3.14159 * radius * radius

        Rectangle { width, height } ->
            width * height


describe : Array Shape -> String
describe shapes =
    when Array.maximum (Array.map area shapes) is
        Just biggest ->
            "The largest area is " ++ String.fromFloat biggest

        Nothing ->
            "There are no shapes"
```

A `when` has a branch for every case. An empty array has no largest area,
and `Array.maximum` says so with `Nothing` rather than a null, so `describe`
must handle it.

<details class="more">
<summary>What the compiler says when the <code>Nothing</code> branch is left out</summary>

```
-- MISSING PATTERNS ---------------------------------------------- src/Main.geng

This `when` does not have branches for all possibilities:

24|>    when Array.maximum (Array.map area shapes) is
25|>        Just biggest ->
26|>            "The largest area is " ++ String.fromFloat biggest

Missing possibilities include:

    Nothing

I would have to crash if I saw one of those. Add branches for them!
```

</details>

[What can still go wrong?](@/docs/error-handling.md#what-can-still-go-wrong)

## Asserts, checked at compile time

Other languages check many things with an assert while the program runs: is
this index in range? is this array empty? is this number between 0 and 100?
can this sum overflow? In Geng these rules go in a function's type, and the
compiler checks every call against them before the program is built. You
check once where the data comes in, and the compiler proves the rule holds
everywhere after that. Code past that point doesn't repeat the check, doesn't
slow down for it, and can't forget it.

### Fields that must agree

A rule can sit on a type, too. Every place that builds or changes a value of
that type must prove the new value keeps the rule, and every place that reads
one can rely on it. Here a game character's health may never be more than
its maximum:

```geng
type alias Player =
    { name : String
    , health : Int
    , maxHealth : Int
        where 0 <= health && health <= maxHealth && 1 <= maxHealth && maxHealth <= 999
    }
```

<details class="more">
<summary>How every change to a <code>Player</code> is held to its rule</summary>

```geng
-- A potion heals 50, but never past the maximum.
drinkPotion : Player -> Player
drinkPotion p =
    { p | health = min p.maxHealth (p.health + 50) }


-- A curse lowers the maximum by 100, and health has to come down with it.
curse : Player -> Player
curse p =
    let
        newMax =
            max 1 (p.maxHealth - 100)
    in
    { p | maxHealth = newMax, health = min p.health newMax }
```

`drinkPotion` changes one field, so the compiler asks whether the new health
still fits under the maximum, and `min p.maxHealth ...` guarantees it. Leave
the `min` out and the program doesn't build. The compiler shows a player
whose maximum is 1, healed to 50:

```
-- CANNOT SHOW A REFINEMENT -------------------------------------- src/Main.geng

Every `Player` keeps this, so one made here must:

    0 <= player.health && player.health <= player.maxHealth
        && 1 <= player.maxHealth && player.maxHealth <= 999

and I cannot show it here:

17|     { p | health = p.health + 50 }
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

Here, with the new record's fields, that is:

    0 <= p.health + 50 && p.health + 50 <= p.maxHealth && 0 < p.maxHealth
        && p.maxHealth <= 999

What I know here:

    0 <= p.health && p.health <= p.maxHealth && 0 < p.maxHealth
        && p.maxHealth <= 999
        from the invariant of `Player`

With `p.health = 0` and `p.maxHealth = 1`, it is False.
```

`curse` is subtler. It lowers `maxHealth`, but the rule ties the two fields
together, so health may now be too high. Forget `health = min p.health newMax`
and the compiler refuses, showing a player at full health, 2 of 2, whose
maximum drops to 1. You changed one field, and the rule made you deal with
the other:

```
-- CANNOT SHOW A REFINEMENT -------------------------------------- src/Main.geng

Every `Player` keeps this, so one made here must:

    0 <= player.health && player.health <= player.maxHealth
        && 1 <= player.maxHealth && player.maxHealth <= 999

and I cannot show it here:

27|     { p | maxHealth = newMax }
        ^^^^^^^^^^^^^^^^^^^^^^^^^^

Here, with the new record's fields, that is:

    0 <= p.health && p.health <= newMax && 0 < newMax && newMax <= 999

What I know here:

    0 <= p.health && p.health <= p.maxHealth && 0 < p.maxHealth
        && p.maxHealth <= 999
        from the invariant of `Player`
    (p.maxHealth - 100 <= 0 && newMax == 1)
        || (0 < p.maxHealth - 100 && p.maxHealth - 100 == newMax)
        from `max` on line 25

With `newMax = 1`, `p.health = 2` and `p.maxHealth = 2`, it is False.
```

The rule also caps `maxHealth` at 999, which is how the compiler knows
`p.health + 50` can't overflow. Everywhere else in the program, any
`Player` can be read knowing its health is between 0 and its maximum, with
no check at run time. In [puritty](https://github.com/gilramir/puritty), a
terminal emulator written in Geng, a rule like this on the screen's layout
is what lets every read of a screen row be proved inside the buffer. See
[Refinement types](@/docs/intro-to-refinement-types.md).

</details>

Geng is not a proof assistant like [Lean](https://lean-lang.org/) or
[Rocq](https://rocq-prover.org/). You don't write proofs, and
the compiler doesn't claim your program does what you meant. Its rules are
refinement types, the approach of
[Liquid Haskell](https://ucsd-progsys.github.io/liquidhaskell/) and
[Flux](https://flux-rs.github.io/flux/) for Rust: a rule is a condition on a
value, and a solver checks it with no proof written by hand. Geng's solver
reasons about whole numbers (lengths, indexes, counts and ranges), and when it
can't show a rule holds, the program doesn't build.

## Every order, not just the ones you thought of

Some bugs show up only when things happen in an unlucky order: two people
book the last seat at once, a process dies between two writes, a retry gives
up just as the answer arrives. A unit test checks the orders you thought of.
Geng's tools try all of them, on your real code rather than on a separate
model of it.

[`Geng.Explore`](@/docs/explore.md) runs a state machine through every order
of its steps inside `geng test`, and a broken rule fails the test with the
shortest list of steps that reaches it. It works like a model checker such as
TLA+'s TLC, but the steps are your own Geng functions. In
[puritty](https://github.com/gilramir/puritty) it found a race no other test
had reached: once a file operation could fail, a starting window could claim
one that was still being forgotten.

{% <booking_states size="small"> %}
Every state of the guide's first example: two customers, one seat, and a
ticket server's real booking function. The search reports the heavy path,
where both book the last seat; after the fix, the second is told it is sold
out.
{% </booking_states> %}

[`geng simulate`](@/docs/simulation.md) does the same for whole programs whose
effects run as `Task`s. A simulation build runs the clock, timers, file
system, child processes and streams on a simulated world. It tries every order
of events within a growing bound, then random seeds. A failure prints what
happened, step by step, and a string that replays that exact run. Geng's own
compiler runs under it, from `geng make` to the finished program, and one
simulated fault found a build that left its lock file empty.

For a design that spans several programs, a TLA+ model is still the right
tool. Our model of the
[Story Point Saloon](https://github.com/gilramir/story-point-saloon)'s server
found three faults. Explore and simulate check the code itself, which a model
can drift away from. On the BEAM target, `--debug-info` lets
[Concuerror](https://concuerror.com/) explore the compiled program.

## A report for you, and for your LLM

Code an LLM writes compiles, reads well, and can still hide a
`Maybe.withDefault 0` that quietly turns a missing value into a wrong
answer. `geng report proofs` finds every such fallback, a default value or a
`Nothing` branch, and says whether it can ever run, and when. Here are two
functions that end the same way:

```geng
{-| The first score, or 0 when there are none. -}
firstScore : Array Int -> Int
firstScore scores =
    Array.first scores
        |> Maybe.withDefault 0


{-| The middle of a list that is never empty. -}
middle : (scores : Array Int where Array.length scores > 0) -> Int
middle scores =
    Array.get (Array.length scores // 2) scores
        |> Maybe.withDefault 0


total : Int
total =
    firstScore [ 3, 1 ] + middle [ 4, 5, 6 ]
```

<div class="checks" role="figure" aria-label="What geng report proofs reports for this program">
<div class="checks-head"><span class="checks-prompt">$ geng report proofs Main</span><span class="checks-scope">scores</span></div>
<div class="checks-totals">
<span class="checks-total held"><b>1</b> checks hold</span>
<span class="checks-total never"><b>1</b> fallbacks never run</span>
<span class="checks-total reach"><b>1</b> can run</span>
<span class="checks-total open"><b>0</b> open</span>
</div>
<div class="checks-module">Main</div>
<div class="checks-row"><span class="chip reach">can run</span><code class="checks-def">firstScore</code><span class="checks-line">:10</span><span class="checks-what">the default of <code>Maybe.withDefault</code> is used when <code>Array.length scores = 0</code></span></div>
<div class="checks-row"><span class="chip never">never runs</span><code class="checks-def">middle</code><span class="checks-line">:17</span><span class="checks-what">the default of <code>Maybe.withDefault</code> is never used</span></div>
<div class="checks-row"><span class="chip held">checks hold</span><code class="checks-def">total</code><span class="checks-line"></span><span class="checks-what">1 refined condition met</span></div>
</div>

The two functions look alike, and the report tells them apart.
`firstScore`'s 0 can be returned, and only for an empty list: is 0 the right
answer there, or should the caller have known there were no scores?
`middle`'s 0 never can, because the rule on its argument says the list is
not empty, and the call in `total` was checked against that rule.

Each row is one of four kinds:

- **checks hold**: every rule the function relies on is proved.
- **never runs**: a fallback the compiler proved can't be reached.
- **can run**: a fallback that can be reached, with the values that reach it.
- **open**: something the compiler couldn't settle, such as a sum that might
  overflow, with values that break it.

The *can run* rows are your review list: each place the program may fall
back on a default instead of failing, and the input that makes it. You read
those rows instead of every line. An LLM can work through the same list:
turn a reachable fallback into a rule the compiler checks, build again, and
watch the row move to *never runs*.
[Case study: puritty's proofs](@/docs/proofs-report.md)
follows a terminal emulator, written largely by an LLM, through nine rounds
of that.

## Reliable everywhere

One program, the same behavior on every target.

<div class="platforms">
<table>
<tr>
<!-- Geng builds native programs for Linux and Windows. When macOS lands, add it:
<td><span class="logo-tile os-cluster"><img src="/icons/linux.svg" alt="Linux"><img src="/icons/apple.svg" alt="macOS"><img src="/icons/windows.svg" alt="Windows"></span></td>
-->
<td><span class="logo-tile os-cluster os-pair"><img class="tux" src="/icons/linux-tight.svg" alt="Linux"><img src="/icons/windows.svg" alt="Windows"></span></td>
<td><span class="logo-tile"><img src="/icons/erlang.svg" alt="" width="48" height="48"></span></td>
<td><span class="logo-tile"><img src="/icons/javascript.svg" alt="" width="48" height="48"></span></td>
<td class="soon"><span class="logo-tile"><img src="/icons/wasm.svg" alt="" width="48" height="48"></span></td>
<td class="soon"><span class="logo-tile"><img src="/icons/java.svg" alt="" width="48" height="48"></span></td>
</tr>
<tr>
<td><strong>Native</strong></td>
<td><strong>Erlang BEAM</strong></td>
<td><strong>JavaScript</strong></td>
<td class="soon"><strong>WebAssembly</strong><span class="soon-badge">Planned</span></td>
<td class="soon"><strong>JVM</strong><span class="soon-badge">Planned</span></td>
</tr>
<tr>
<td>for speed</td>
<td>for extreme uptime</td>
<td>browser and Node.js</td>
<td class="soon">anywhere WASM runs</td>
<td class="soon">for interop</td>
</tr>
</table>
</div>

See [Platforms and targets](@/docs/platforms.md).

---

[Get started](@/docs/getting-started.md) ·
[Standard library documentation](https://packages.geng-lang.org/) ·
Geng 0.1.0, the first release, is out as an
alpha; see [Status and roadmap](@/docs/status.md).

Geng started as a fork of [Gren](https://gren-lang.org), which is itself a
fork of [Elm](https://elm-lang.org). We thank everyone who has contributed
to those languages: without them, we would not have had such a strong
foundation.
