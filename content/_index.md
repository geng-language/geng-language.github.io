+++
title = "Geng"
description = "Correct by construction. Reliable everywhere."
+++

<p class="hero-title">Checked before it runs.</p>

Geng is a small, pure functional language that moves the checks other
languages make at run time into the compiler. No null, no exception to forget,
and rules on your data that the compiler proves on every call.  Your LLM can
write in any programming language, so have it write in a language
with stronger compiler-time enforcement. After all, if your program isn't
correct, what's the point?

<p class="hero-actions">
<a class="button primary" href="/docs/getting-started/">Get started</a>
<a class="button" href="/docs/why-geng/">Why Geng?</a>
<a class="button" href="/docs/status/">Status and roadmap</a>
</p>

## A rule the compiler holds you to

Put a rule in a type, and every change to a value has to conform to it. Here a
player's health may never pass its maximum. A potion that heals 50 points without
checking health doesn't build:

<div class="showcase">

```geng
type alias Player =
    { name : String
    , health : Int
    , maxHealth : Int
        where 0 <= health && health <= maxHealth
            && 1 <= maxHealth && maxHealth <= 999
    }


drinkPotion : Player -> Player
drinkPotion p =
    { p | health = p.health + 50 }
```

```
-- CANNOT SHOW A REFINEMENT -------------------------------------- src/Main.geng

Every `Player` keeps this, so one made here must:

    0 <= player.health && player.health <= player.maxHealth
        && 1 <= player.maxHealth && player.maxHealth <= 999

and I cannot show it here:

18|     { p | health = p.health + 50 }
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

With `p.health = 0` and `p.maxHealth = 1`, it is False.
```

</div>

<p class="showcase-note">Instead, write <code>min p.maxHealth (p.health + 50)</code> and it builds, and every other function can read a <code>Player</code> knowing the rule holds, with no check at run time. The compiler has checked all paths. <a href="/docs/why-geng/#asserts-checked-at-compile-time">The whole example</a></p>

## What to ask your LLM

1. *"Write it in Geng. Read `geng help --llm` first."*
2. *"Put every rule in the spec into the types: ranges, lengths, which fields
   depend on which. Keep going until it builds."* ([Refinement types](@/docs/intro-to-refinement-types.md))
3. *"Run `geng report proofs`. For each fallback it lists, either remove it
   or tell me why it should stay."* ([The proofs report](@/docs/proofs-report.md))
4. *"Write the protocol as a `Geng.Explore` test, with its rules as checks,
   and fix the code until every state passes and every lock is eventually
   released."* ([Testing every order](@/docs/explore.md))
5. *"Write a simulation of the whole program, and fix it until
   `geng simulate` finds no order of events that fails."* ([Simulating a program](@/docs/simulation.md))

Each step ends in a check the compiler runs, so you know when the LLM is really done.

And for a design that spans several programs, before any code: *"Model it in
TLA+ and check it with TLC. Then write the Geng with the model's states and
messages as its types, one branch for each action."* A 223-line model of our
[Story Point Saloon](https://github.com/gilramir/story-point-saloon)'s server
found three faults this way. ([When to use
TLA+](@/docs/explore.md#when-to-use-tla-instead))

## Why Geng

<div class="pillars">
<a class="pillar" href="/docs/why-geng/#correct-by-construction">
<h3>No crash left unhandled</h3>
<p>No null pointer, no exception to forget, no case left out. If it compiles, those crashes cannot happen.</p>
</a>
<a class="pillar" href="/docs/why-geng/#asserts-checked-at-compile-time">
<h3>Asserts, proved at compile time</h3>
<p>Ranges, lengths and indexes go in the types. Check once where data comes in, and the compiler proves it everywhere after.</p>
</a>
<a class="pillar" href="/docs/why-geng/#every-order-not-just-the-ones-you-thought-of">
<h3>Check every order of events</h3>
<p>Races and crashes between two writes, found by trying every order of events on your real code, not a model of it.</p>
</a>
<a class="pillar" href="/docs/why-geng/#a-report-for-you-and-for-your-llm">
<h3>A review list for LLM code</h3>
<p><code>geng report proofs</code> lists every fallback that can run, and the input that reaches it. Review those, instead of every line, to check if they're intended.</p>
</a>
</div>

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

## Built with Geng

<div class="apps">
<div class="app">
<a href="https://gilramir.github.io/puritty/"><img src="/apps/puritty.webp" alt="puritty showing file names, a table and git commit messages in Korean, Japanese, Chinese and Thai, with every column lined up" width="640" height="400" loading="lazy"></a>
<h3><a href="https://gilramir.github.io/puritty/">puritty</a></h3>
<p class="app-target">Native · Linux and Windows</p>
<p>A terminal emulator that gets Korean, Chinese, Japanese and Thai right, and on Linux stays fast over <code>ssh -X</code>.</p>
<p class="app-links"><a href="https://gilramir.github.io/puritty/">Home page</a> · <a href="https://github.com/gilramir/puritty">Source</a></p>
</div>
<div class="app">
<a href="https://saloon.hangil.app/"><img src="/apps/saloon.webp" alt="Story Point Saloon: cards dealt face down on a saloon's felt table while the last engineer picks one" width="640" height="400" loading="lazy"></a>
<h3><a href="https://saloon.hangil.app/">Story Point Saloon</a></h3>
<p class="app-target">BEAM server · JavaScript page</p>
<p>Live story-point estimation for a team. One set of rules, compiled for both server and page.</p>
<p class="app-links"><a href="https://saloon.hangil.app/">Try it</a> · <a href="https://github.com/gilramir/story-point-saloon">Source</a></p>
</div>
<div class="app">
<a href="https://ohnotype.hangil.app/"><img src="/apps/ohnotype.webp" alt="Oh No! Type!'s title screen, with a choice of English, Korean, Thai, Japanese and Chinese" width="640" height="400" loading="lazy"></a>
<h3><a href="https://ohnotype.hangil.app/">Oh No! Type!</a></h3>
<p class="app-target">JavaScript · browser</p>
<p>A touch-typing game for many languages and keyboards, as a static site with no server.</p>
<p class="app-links"><a href="https://ohnotype.hangil.app/">Play it</a> · <a href="https://github.com/gilramir/ohnotype">Source</a></p>
</div>
</div>

---

Geng 0.1.0, the first release, is out as an alpha: [get it here](https://github.com/geng-language/geng/releases/tag/v0.1.0), and see [Status and roadmap](@/docs/status.md).
It started as a fork of [Gren](https://gren-lang.org), itself a fork of
[Elm](https://elm-lang.org), and we thank everyone who built them.
