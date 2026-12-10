+++
title = "Geng"
description = "Correct by construction. Reliable everywhere."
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

## Runtime asserts, moved to compile time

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

Every `Player` keeps this, so a record of its shape built or updated here must:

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

Every `Player` keeps this, so a record of its shape built or updated here must:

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

`geng simulate` (coming soon) does the same for whole programs whose effects
run as `Task`s. A simulation build runs the clock, timers, file system, child
processes and streams on a simulated world. It tries every order of events
within a growing bound, then random seeds. A failure prints what happened,
step by step, and a string that replays that exact run. Geng's own compiler
runs under it, and the search checks two builds racing to fetch the same
package into its cache.

For a design that spans several programs, a TLA+ model is still the right
tool. Our model of the
[Story-Point Saloon](https://github.com/gilramir/story-point-saloon)'s server
found three faults. Explore and simulate check the code itself, which a model
can drift away from. On the BEAM target, `--debug-info` lets
[Concuerror](https://concuerror.com/) explore the compiled program.

## A report for you, and for your LLM

Code an LLM writes compiles, reads well, and can still hide a
`Maybe.withDefault 0` that has a code smell. The checks report (coming soon) lists
what the compiler proved, function by function. It also lists every fallback
in the program, a `Nothing` branch or a default value, and says which ones
can never run and which ones can. You can see where the program relies on a
proof and where it relies on a fallback, without reading every line. The same
report is something the LLM can act on: turn a reachable fallback into a rule
the compiler checks, build again, and watch the count go down.

From the report for [puritty](https://github.com/gilramir/puritty), a
terminal emulator written in Geng:

<div class="checks" role="figure" aria-label="An excerpt of the checks report for puritty">
<div class="checks-head"><span class="checks-prompt">$ geng checks</span><span class="checks-scope">puritty · vt, the terminal core</span></div>
<div class="checks-totals">
<span class="checks-total held"><b>107</b> checks hold</span>
<span class="checks-total never"><b>14</b> fallbacks never run</span>
<span class="checks-total reach"><b>180</b> can run</span>
<span class="checks-total open"><b>14</b> open</span>
</div>
<div class="checks-module">Vt.Charset</div>
<div class="checks-row"><span class="chip held">checks hold</span><code class="checks-def">go</code><span class="checks-line"></span><span class="checks-what">1 read in range · 21 contract checks · 10 sums cannot wrap · 1 fallback never runs</span></div>
<div class="checks-module">Vt.View</div>
<div class="checks-row"><span class="chip never">never runs</span><code class="checks-def">cellAt</code><span class="checks-line">:1092</span><span class="checks-what">the default of <code>withDefault</code> is never used</span></div>
<div class="checks-row"><span class="chip open">open</span><code class="checks-def">cellAt</code><span class="checks-line">:1089</span><span class="checks-what"><code>row + x</code> can wrap, when <code>row = -2147483648</code>, <code>x = -1</code></span></div>
<div class="checks-module">Vt.Cursor</div>
<div class="checks-row"><span class="chip reach">can run</span><code class="checks-def">param</code><span class="checks-line">:86</span><span class="checks-what">the <code>Nothing</code> branch runs when <code>Array.length params = 0</code></span></div>
</div>

The first is the EUC-KR decoder: its table read is proved in range, because
the decoder's state carries a rule the compiler checks at every step. The
last is a fallback that runs by design, when an escape sequence leaves out its
parameter, and the report shows the values that reach it so you can decide
that at a glance.
[Case study: puritty's checks, round by round](@/docs/checks-report.md)
follows how puritty used it over nine rounds.

## Reliable everywhere

One program, the same behavior on every target.

<div class="platforms">
<table>
<tr>
<!-- Geng ships with Linux and Windows toolchains. When macOS lands, add it:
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
<td class="soon"><strong>WebAssembly</strong><span class="soon-badge">Coming soon</span></td>
<td class="soon"><strong>JVM</strong><span class="soon-badge">Coming soon</span></td>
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

[Get started](@/docs/getting-started.md) · Geng is not released yet; see
[Status and roadmap](@/docs/status.md).

Geng started as a fork of [Gren](https://gren-lang.org), which is itself a
fork of [Elm](https://elm-lang.org). We thank everyone who has contributed
to those languages: without them, we would not have had such a strong
foundation.
