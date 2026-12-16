+++
title = "Geng for Elm and Gren programmers"
description = "What is different in Geng if you already know Elm or Gren."
weight = 30
+++

Geng is a fork of Gren, and the syntax is still Gren's. If you know Gren, most
Geng code will look familiar. The changes are mostly underneath: numbers,
strings, equality and effects now mean the same thing on every platform Geng
runs on, instead of whatever JavaScript does.

If you know Elm but not Gren, read [From Elm](#from-elm) first.

## At a glance

| | Elm | Gren | Geng |
|---|---|---|---|
| Runs on | browser | browser, Node.js | browser, Node.js, BEAM, native; WasmGC and JVM planned |
| Collections | `List` | `Array` | `Array` |
| Tuples | yes | no | no |
| Pattern matching | `case ... of` | `when ... is` | `when ... is` |
| `Int` | JS number | JS number | exactly 32 bits, wrapping |
| Other number types | none | none | `Int64`, `UInt32`, `UInt64`, `Float32`, 8/16-bit types, `BigInt` and `BigDecimal` |
| `number`, `comparable` | built-in supertypes | built-in supertypes | classes: `Num`, `Ord`, and others |
| `Dict` keys | `comparable` only | `comparable` only | any `Ord` type, including your own |
| `==` on functions | runtime crash | runtime crash | compile error |
| Debug printing | `Debug.toString` | `Debug.toString` | `inspect`, allowed everywhere |
| `main` | `Browser.*` program | `Node.defineProgram` etc. | `main : Task Never {}`, which may be `Browser.sandbox` or `Browser.element` |
| `Cmd`, `Sub`, ports | yes | yes | no `Sub` or ports; a browser program's `update` asks for work with a `Command` |
| Host interop | ports | ports, kernel code | typed `@extern` declarations |
| Manifest | `elm.json` | `gren.json` | `geng.toml` |
| Packages from | registry | registry | git, identified by URL |
| File extension | `.elm` | `.gren` | `.geng` |

Existing Gren packages do not compile unchanged. Compatibility ends at the
fork.

## New syntax

Everything else is Gren's syntax. The additions:

- **`class` and `instance`** declarations. For now only the standard packages
  may write them.
- **Constraints**: `Eq a =>`, `Num a =>` and so on, in type signatures.
- **Attributes**: `@derive`, `@extern`, `@externPure`, `@capability`,
  `@affine` and `@measure`.
- **Refinements** and **`taken`** in signatures: `(i : Int where 0 <= i)`
  and `(taken b : Builder a)`. See
  [Geng's type system](@/docs/type-system.md).
- **Expression annotations**: `(e : T)` gives an expression a type in place.
  This is how a literal gets a type other than its default: `(42 : Int64)`.

One piece of Gren's syntax is refused: `exposing (..)`, on a module header
and on an import alike. An `exposing` list names each thing it exposes or
brings in, and the compiler's error gives the list to write. `Type(..)`
still exposes a type's constructors.

See [Keywords](@/reference/keywords.md).

## Numbers

In Gren, `Int` is documented as 32 bits but is a JavaScript double in
practice. In Geng, `Int` is **exactly 32 bits on every platform**, and
overflow wraps.

For other sizes there are `Int64`, `UInt32`, `UInt64` and `Float32`, each with
its own module, plus `Int8`, `UInt8`, `Int16` and `UInt16` for binary formats.
`BigInt` is an integer of any size, and `BigDecimal` an exact decimal number
that rounds only when you ask it to; both are in `core`.

Literals have a default type: `42` is an `Int` and `1.5` is a `Float`. For
another type, annotate it, or let the type signature decide:

```geng
big : Int64
big =
    5000000000                  -- fine: the signature makes it an Int64

later =
    (5000000000 : Int64)        -- the same, written in place
```

An integer literal that does not fit its type is a compile error.

A pattern can match a negative number, which Gren refuses. Write the minus
sign right before the digits, as in `-1 ->`, the way you would write the
literal in an expression.

Arithmetic never crashes and never produces a value outside its type:

- `x // 0` is `0`, and `remainderBy 0 n` is `n`.
- Shift counts past the width are clamped.
- Lossy conversions saturate.
- Floats are IEEE 754 everywhere. `nan == nan` is `True` and NaN sorts last,
  so floats are safe to use as `Dict` keys.

`String.fromFloat` prints the same text on every platform, and whole numbers
keep a decimal point: `String.fromFloat 123` is `"123.0"`.

`Time.Posix` is built on `Int64` milliseconds, because milliseconds since 1970
do not fit in 32 bits.

## Classes replace `number`, `comparable` and `appendable`

Gren's special supertypes are gone. In their place are ordinary classes:

| Gren | Geng |
|---|---|
| `number` | `Num` (and `Integral`, `Fractional`, `Bits`) |
| `comparable` | `Ord` |
| `appendable` | `Appendable` |
| `==` for any type | `Eq` |

```geng
total : Num a => Array a -> a
total values =
    Array.foldl (+) 0 values
```

You rarely write instances. The compiler derives `Eq`, `Ord` and `Inspect`
structurally for every type whose constructors are exposed. An abstract type
asks for them with `@derive`:

```geng
@derive(Eq, Ord, Inspect)
type Sku
    = Sku { vendor : String, code : UInt32 }
```

What you get from this:

- **Custom types as `Dict` and `Set` keys.** `Dict Sku Int` works.
- **`==` on functions is a compile error**, not a runtime crash.

Geng deliberately stops there. Classes take one type parameter, and there are
no higher-kinded types, so there is no `Functor` or `Monad`.

One rule to know: a value without a type annotation does not stay
polymorphic over a numeric type. `zero = 0` takes the type of its first use;
write `zero : Num a => a` to keep it general.

## `inspect` replaces `Debug.toString`

`inspect : Inspect a => a -> String` turns any value into a string. Unlike
`Debug.toString`, it is allowed in packages and in optimized builds, and its
output is the same on every platform:

```geng
inspect { name = "Ana", age = 36 }
-- "{ age = 36, name = \"Ana\" }"      (fields in alphabetical order)

inspect (1250000 : Int64)
-- "(1250000 : Int64)"
```

`Debug.log` still exists, has the type `Inspect a => String -> a -> a`, and
is for development only: an optimized build refuses it, and so does a
package, as with all of `Debug`.

## Strings and `Char`

- `String` is opaque. The `*Units` functions (`unitLength`, `sliceUnits` and
  so on) are gone, and every index is a codepoint index.
- `compare` on strings is codepoint order. For characters outside the Basic
  Multilingual Plane this differs from JavaScript's order.
- `Char` is a Unicode codepoint, not a one- or two-unit string.
  `Char.fromCode` returns a `Maybe Char`.
- Case mapping, whitespace and grapheme clusters come from Geng's own Unicode
  tables, so they give the same answer on every platform. `Geng.unicodeVersion`
  names the version, and `Geng.version` the release that built the program.
- `String.Regex` has left `core`.

## Programs and effects

This is the largest change for application code.

{% <pure_boundary> %}
The pure space is the same as in Elm and Gren; the doors are different. Ports, `Cmd` and `Sub` are gone. Tasks call host code through `@extern`, and events come in through a `Source`.
{% </pure_boundary> %}

- **`main : Task Never {}`** is the only kind of `main`, on every platform.
  There is no `Node.defineProgram`, no `Init`, no `update` loop that the
  runtime drives. The program runs `main` and ends when it finishes.
- **`Sub`, ports and effect managers are gone, and so is `core`'s `Cmd`.**
  Everything effectful is a `Task`.
- **`Source`** replaces subscriptions. A `Source msg` is a mailbox: something
  outside the program puts messages in, and a `Task` loop takes them out with
  `Source.next`. Timers and listeners take the `Source` to deliver into:

  ```geng
  Time.every : Float -> Source msg -> (Posix -> msg) -> Task x Timer
  ```

- **`Console.write` and `Console.writeErr`** are in `core`.
- **Capabilities.** Tokens such as `FileSystem.Permission` can only be created
  by the application, so a dependency cannot touch the file system unless you
  pass it one.
- **New `Task` functions**: `Task.bracket` and `Task.finally` guarantee
  cleanup on success, failure and cancellation; `Task.race` runs tasks until
  the first finishes and cancels the rest; `Task.parallel` runs tasks on
  multiple cores where the platform has them.

The Elm Architecture is not built into the language. It is an ordinary
library in the `browser` package, built on `Source`. `Browser.sandbox` takes
a model, `update` and `view`, and is the task `main` runs:

```geng
module Main exposing (main)

import Browser
import Html exposing (Html)
import Html.Events
import Task exposing (Task)


type Msg
    = Increment


main : Task Never {}
main =
    Browser.sandbox
        { node = "app"
        , init = 0
        , update = update
        , view = view
        }


update : Msg -> Int -> Int
update msg count =
    when msg is
        Increment ->
            count + 1


view : Int -> Html Msg
view count =
    Html.button [ Html.Events.onClick Increment ] [ Html.text (String.fromInt count) ]
```

`Browser.element` is the same with work to do: its `update` returns the next
model and a `Command` (from the `Command` module), which runs tasks and
starts or stops listeners. There is no `Sub`: a listener, such as one from
`Browser.Events`, is a task that registers on the program's `Source`, and the
program keeps it in its model until it removes it.

A command starts after the view of the model it came with is drawn, so
`Browser.Dom.focus` finds an element that the same `update` added, with no
`Process.sleep` and no wait for an animation frame. `focus` also fails with
`NotFocusable` when the element does not take the focus, such as a disabled
button, where Elm and Gren answer as if it had. Smooth scrolling is the
page's CSS `scroll-behavior`, so there is no `slideViewport`. Where `focus`
scrolls differs between browsers, so `focusWithoutScrolling` followed by
`scrollIntoView` is there for the same scroll in every one.

There is no `Browser.application` and no `Navigation.Key`. A program is
always an `element` in a node of its own, and `Browser.Navigation.onChange`
takes over the page's links, all of them or those under a path, with the
browser's Navigation API. The browser decides what a navigation is, so a link
with no `href`, a download, a Ctrl-click and `target="_blank"` do what they
always do. `pushUrl` takes a path, a query or a whole URL, and its change
comes back through `onChange`, as a link's does. Back and Forward put the
scroll position back once the view is drawn.

## Interop

Gren's kernel JavaScript and its ports are replaced by typed `@extern`
declarations. The declaration is Geng, with a real type; the implementation is
a plain file in the host language.

```geng
@extern(js, "Time", "now")
nowWith : (Int64 -> posix) -> Task x posix
```

See [Interop](@/docs/interop.md).

## Packages and tooling

- The manifest is `geng.toml`. Source files end in `.geng`.
- A package is identified by a URL path such as
  `github.com/you/project-core`. There is no registry: packages are fetched
  from git, and `geng.lock` pins exact commits.
- The standard packages (`core`, `node`, `browser`, `os`, `test`, `url`
  and the rest) come with the toolchain and are never listed as
  dependencies.
- A module of your own may have the name of a standard module, `core`'s
  `Dict` or `Time` included, and your imports then get yours. Only the eight
  default imports (`Basics`, `Array`, `Maybe`, `Result`, `String`, `Char`,
  `Debug`, `Inspect`) keep their names. Elm and Gren refuse every one of
  `core`'s names. See [Module names](@/docs/repositories.md#module-names).
- `geng fmt` is part of the compiler and has one format, with nothing to
  configure. `geng fmt --check` changes nothing and fails if a file is not
  formatted, for CI.
- Several packages and programs in one repository make a
  [workspace](@/docs/repositories.md#several-packages-in-one-repository-a-workspace),
  whose members name each other as `"workspace"`.
- There is no REPL.

The commands you will reach for first:

| Command | What it does |
|---|---|
| `geng init` | start a project: a `geng.toml` and a `src/` ([Getting started](@/docs/getting-started.md)) |
| `geng make`, `geng run`, `geng test` | build a program, build and run it, run the project's tests |
| `geng doc` | read the documentation of any package, module or name the project can reach; `geng doc --search fold` finds names |
| `geng help` | the built-in guide; `geng help language` covers this page's ground, and `geng help --llm` is what a language model should read first |
| `geng report proofs` | report what the compiler proved about a program, and where it falls back to a default ([a case study](@/docs/proofs-report.md)) |

See [Tooling](@/reference/tooling.md).

## From Elm

If you are coming straight from Elm, these Gren changes apply too:

- `List` is replaced by `Array`, and `[ 1, 2, 3 ]` is an array. There is no
  `::`.
- There are no tuples. Use a record: `{ x = 1, y = 2 }`.
- `case x of` is written `when x is`.
- A custom type's constructor takes at most one argument. Use a record for
  more: `Rectangle { width : Float, height : Float }`.
- Names cannot shadow other names in scope.
