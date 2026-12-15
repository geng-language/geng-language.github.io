+++
title = "Geng"
description = "Correct by construction. Reliable everywhere."
+++

<p class="hero-title">Checked before it runs.</p>

Geng is a small, pure functional language that moves the checks other
languages make at run time into the compiler. No null, no exception to forget,
and rules on your data that the compiler proves on every call. That matters
even more now that LLMs write much of our code.

<p class="hero-actions">
<a class="button primary" href="/docs/getting-started/">Get started</a>
<a class="button" href="/docs/why-geng/">Why Geng?</a>
<a class="button" href="/docs/status/">Status and roadmap</a>
</p>

## A rule the compiler holds you to

Put a rule in a type, and every change to a value has to keep it. Here a
player's health may never pass its maximum. A potion that heals 50 without
checking doesn't build:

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

<p class="showcase-note">Abridged. Write <code>min p.maxHealth (p.health + 50)</code> and it builds, and every other function can read a <code>Player</code> knowing the rule holds, with no check at run time. <a href="/docs/why-geng/#asserts-checked-at-compile-time">The whole example</a></p>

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
<h3>Every order, not just yours</h3>
<p>Races and crashes between two writes, found by trying every order of events on your real code, not a model of it.</p>
</a>
<a class="pillar" href="/docs/why-geng/#a-report-for-you-and-for-your-llm">
<h3>A review list for LLM code</h3>
<p><code>geng report proofs</code> lists every fallback that can run, and the input that reaches it. Read those, not every line.</p>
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

---

Geng is not released yet; see [Status and roadmap](@/docs/status.md).
It started as a fork of [Gren](https://gren-lang.org), itself a fork of
[Elm](https://elm-lang.org), and we thank everyone who built them.
