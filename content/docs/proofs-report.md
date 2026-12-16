+++
title = "Case study: puritty's proofs"
description = "How puritty, a terminal emulator written in Geng, used geng report proofs to turn silent defaults into proofs, and the bugs it found on the way."
weight = 25
aliases = ["/docs/checks-report/"]
+++

[puritty](https://github.com/gilramir/puritty) is a terminal emulator
written in Geng, about 30,000 lines, much of it written by an LLM. Code
like that compiles and reads well, and reviewing all of it line by line
does not scale. So we asked a smaller question:

**Where does the program rely on something the compiler proved, and where
does it quietly fall back to a default?**

`geng report proofs` answers it. This page shows what it said about
puritty, what we changed, and the twenty bugs it led us to.

## Fallbacks

Reading from an array can fail, because the index may be past the end. So
`Array.get` returns a `Maybe`, and the code has to say what happens when
nothing is there:

```geng
when Array.get i rows is
    Just row ->
        row

    Nothing ->
        emptyRow          -- a fallback

Maybe.withDefault 0 (Array.get i counts)   -- 0 is a fallback too
```

Every `Nothing` or `Err` branch, and every default of `Maybe.withDefault`,
is a **fallback**. Some run by design: input that was cut short, a
setting nobody set. Others are there only because the compiler could not
see that the value is always present. Those hide mistakes: if the index is
ever wrong, the program carries on with `0` or an empty row, and nothing
says so.

## What the report says

```text
1662 checks hold    42 fallbacks never run    740 can run    51 open
open         inWord:661        the product y * cols can wrap, when cols = 46341, y = 46341
can run      param:90          the Nothing branch runs when Array.length params = 0, k = 0
```

- **checks hold**: rules the compiler proved, such as an index in range or
  a sum that cannot wrap.
- **never run**: fallbacks the compiler proved unreachable.
- **can run**: fallbacks the compiler found values that reach, and shows
  them. These are the ones to read.
- **open**: things it could not prove, mostly sums that can wrap, with the
  values that make them wrap.

That was puritty's first report on the whole program: 740 fallbacks that
could run, and 51 open checks. This was the end:

| | checks hold | never run | can run | open | meant |
|---|---:|---:|---:|---:|---:|
| first report | 1,662 | 42 | 740 | 51 | |
| last report | 1,985 | 47 | 125 | 0 | 991 |

The program grew in between, by tabs, tmux integration and new settings,
which added fallbacks of their own. The rest of the page is how the
numbers moved.

## Four ways to remove a fallback

The best fix doesn't prove a fallback unreachable. It removes the need for
one. Each of these is a real change from puritty.

### Take the index away

When a long line is rewrapped after a resize, puritty follows some
positions through the rewrap. It kept two arrays that line up, `marks` and
`found`, and read one at the other's index:

```geng
-- before
Array.indexedMap
    (\k f ->
        if Maybe.withDefault -1 (Array.get k marks) == -2 - j then
```

Nothing told the compiler the arrays were the same length, so the read
needed a fallback, `-1`. Walking both together needs no index at all:

```geng
-- after
Array.map2
    (\m f ->
        if m == -2 - j then
```

One caution: `Array.map2` stops at the shorter array, where the old code
carried on with `-1`. Here the arrays always match. Elsewhere, check what
a fallback was doing before you take it away.

### Put a rule on a type

puritty decodes EUC-KR, a Korean encoding where a character is two bytes.
The decoder keeps the first, the *lead* byte, until the second arrives.
The lead was stored as any `Int`, so the table read that combined the two
bytes needed a fallback:

```geng
Maybe.withDefault 0 (Array.get ((lead - 0x81) * 190 + byte - 0x41) index)
```

A refinement says what a kept lead can be:

```geng
type Decoder
    = Decoder Lead

type alias Lead =
    (lead : Int where lead == 0 || (0x81 <= lead && lead <= 0xFE))
```

The decoder already tested the byte before keeping it, so that test is the
proof. In return the compiler knows the index is inside the table, and the
read needs no fallback:

```geng
Array.getProven ((lead - 0x81) * 190 + byte - 0x41) index
```

`Array.getProven` takes an index the compiler has proved in range, and
returns the element itself, not a `Maybe`.

A rule can also relate a record's fields. puritty keeps a stack of
keyboard modes with the index of the top:

```geng
type alias Keys =
    { stack : Array Int
    , at : Int where 0 <= at && at < Array.length stack
    }
```

Now every read of `stack` at `at` is proved, wherever a `Keys` goes, and
the compiler checks every place that builds one or moves `at`. Two of
those places failed the check. They moved `at` with `modBy 8`, which is
right only while the stack has exactly eight slots, and nothing promised
that. They test the real length now.

### Put a rule on a parameter

Some helpers read at an index their callers had already checked. A rule
on the parameter moves the proof to the callers, where the knowledge is:

```geng
trimmed : (cells : Array Int64) -> (n : Int where n <= Array.length cells) -> Array Int64
```

Inside `trimmed`, the reads need no test. Each caller must prove `n` is in
range, and a caller that couldn't would have been a bug.

### Bound values where they are made

The first report's open line was about a product:

```text
open         inWord:661        the product y * cols can wrap, when cols = 46341, y = 46341
```

46,341 squared is just past the largest `Int`. Nothing said how large a
screen can be. The renderer gets the window's size in one place, so the
bound went there, rows and columns from 1 to 1,000, and a row's start is
computed in one function:

```geng
rowStart : (y : Int where 0 <= y && y < 1000) -> (cols : Int where 1 <= cols && cols <= 1000) -> (r : Int where 0 <= r && r <= 999000)
rowStart y cols =
    clamp 0 999000 (y * cols)
```

The result's range is in the signature, so every caller that adds a column
to it can prove its own sum safe too. All 51 open checks were settled this
way: at the source of the value, not at each use.

## Sums that can wrap

An `Int` wraps past 2,147,483,647, as in C or Java, and a wrapped size or
index is a hard bug to see. The scrollback keeps a count of rows that have
scrolled away, which only grows. It would have wrapped after about an hour
of `yes`, and a selection counted from it would have jumped. The count is
capped now, and the cap is a rule the compiler checks:

```geng
addRows : (a : Int where 0 <= a && a <= 536870912) -> (b : Int where 0 <= b) -> (r : Int where 0 <= r && r <= 536870912)
addRows a b =
    if b > 536870912 - a then
        536870912

    else
        a + b
```

Note the test: `b > cap - a`, not `a + b > cap`. The second would compute
the sum that might wrap in order to ask whether it wraps.

## Fallbacks that are meant

That left about 1,100 fallbacks that could run. Most ran by design, but
nothing in the code said which ones, or why. The keyword `meant` says it
at the fallback itself, with a reason:

```geng
param : Int -> Int -> Array Int -> Int
param k default params =
    when Array.get k params is
        Just 0 ->
            default

        Just v ->
            clamp 1 65535 v

        Nothing ->
            meant Reason.NotSet default
```

`meant Reason.NotSet default` is just `default`; nothing about what runs
changes. The reason is a constructor of a type puritty declares, and its
doc comment says why:

```geng
type Reason
    = {-| what the program in the terminal or the keyboard sent was short, malformed or not what was asked -}
      FromOutside
    | {-| a setting or option is not set, so its default applies -}
      NotSet
```

The report shows the reason beside the values that reach the fallback:

```text
meant        param:90             the Nothing branch runs when Array.length params = 0, k = 0, meant: Vt.Reason.NotSet (a setting or option is not set, so its default applies)
```

A mark is a claim, and the compiler tests it. If a change means a marked
fallback can never run, the report calls the mark `STALE` and fails. A
reason nothing uses fails too.

Every one of the 1,114 was read. Nine reasons covered 991 of them:
input from outside, a setting not set, a menu not open, a name not
known, an index at an edge, a list that ended, a value not known yet, a
pane already closed, and a call to the OS that failed. Of the rest, 122
could never run, for reasons the compiler could not yet see, and **11
were bugs** the fallback was hiding. Most were in the ssh client:

```geng
port = String.toInt (one "port" "22") |> Maybe.withDefault 22
```

A typo in `~/.ssh/config`'s `Port` connected to port 22 without a word.

```geng
Err _ ->
    st
```

A message from the server that could not be decoded was dropped, and the
output it carried was lost. Also: `ServerAliveInterval 1m` silently
became 0, and with no `HOME`, `~/.ssh/config` was read from `/`. Each was
fixed to match OpenSSH, and tested against OpenSSH's own `ssh -G`.

## What it found

| bug | what it did |
|---|---|
| a subtraction in the line rewrap | could wrap |
| the default color lookup | read the palette from its end for a negative index |
| the scrollback's count of rows gone | would wrap after about an hour of output |
| an insert at column 0 | read the buffer's last cell; harmless |
| two binary searches | their midpoint `(lo + hi) // 2` could wrap |
| the renderer's row range | let a negative row through |
| the X11 event decoder | could read past a short buffer from C |
| the tmux list selection | became −1 when the list emptied |
| the ssh client | eleven, above; one was harmless |

## Keeping it that way

`geng report proofs --baseline FILE` records every fallback that can run
and every open check, and fails when a run finds a new one. New code that
adds a silent `Maybe.withDefault 0` is caught. It only works if it runs,
though: puritty once went two days of new features without running it,
and seven new open checks were waiting. Run it in CI.

## What it is not

- **Not faster code.** Reading cells with `getProven`, which skips the
  bounds test, measured slower than the checked read, and unchecked sums
  would have saved a few percent at most. Proofs bought correctness here,
  not speed.
- **Not a measure of correctness.** "Checks hold" says what was proved,
  never that a function does what you meant.
- **Not a list of bugs.** Most fallbacks that can run are the program
  handling input. The values beside each are there so you can judge, and
  `meant` is how you record the judgment.
- **Not a replacement for tests.** The same week, an `Array.append` that
  put the tab order's two halves the wrong way round kept every rule, and a
  test caught it.

`geng help proofs` covers the command, and
[Intro to refinement types](@/docs/intro-to-refinement-types.md) covers
the rules used above.
