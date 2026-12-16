+++
title = "Keywords"
description = "Every reserved word and attribute in Geng, with examples."
weight = 20
+++

## Summary

| Keyword | Used for |
|---|---|
| `module`, `exposing` | declaring a module and what it makes public |
| `import`, `as`, `exposing` | using other modules |
| `type` | declaring a custom type |
| `type alias` | naming a type |
| `if`, `then`, `else` | conditional expressions |
| `when`, `is` | pattern matching |
| `let`, `in` | local definitions |
| `meant` | a fallback that runs by design, with the reason why |
| `as` (in patterns) | naming a whole value while destructuring it |
| `class`, `instance`, `where` | declaring classes and instances (standard packages only, for now) |
| `where` (in a type) | a [refinement](@/docs/intro-to-refinement-types.md): `(n : Int where n > 0)` |
| `taken` (in a type) | an argument the function [uses up](@/docs/builders.md): `(taken b : Builder a)` |

Attributes start with `@` and come before a declaration:

| Attribute | Used for |
|---|---|
| `@derive(...)` | asking for `Eq`, `Ord` or `Inspect` on an abstract type |
| `@extern(...)` | declaring a function implemented in the host language |
| `@externPure(...)` | the same, for a function with no effects |
| `@capability` | marking a value only the application may use |
| `@affine` | marking a custom type that holds a builder, so it is used once |
| `@measure` | a function a [refinement](@/reference/refinement-types.md#measures) may call |
| `@candidate` | refinements checked and reported, never required |

## Modules

`module` names the file's module and lists what it exposes:

```geng
module Inventory exposing (Sku, Item, restock, summary)
```

To expose a custom type together with its constructors, write `Type(..)`.
Without `(..)`, the type is abstract: other modules can use it, but cannot
build or match on its values directly.

```geng
module Shape exposing (Shape(..), area)
```

`import` brings in another module. `as` gives it a shorter name, and
`exposing` lets you use some of its names unqualified:

```geng
import Dict exposing (Dict)
import Beam.Server as Server
import Task exposing (Task)
```

Geng forbids `exposing (..)` on a whole module, in both `module` and `import`
lines, so every name used unqualified is listed where it is imported. The
compiler refuses it and names the list to write instead.

## Types

`type` declares a custom type. Each constructor takes at most one argument,
which is often a record:

```geng
type Shape
    = Circle { radius : Float }
    | Rectangle { width : Float, height : Float }
    | Point
```

`type alias` gives an existing type a name. It does not create a new type:
an `Item` below is interchangeable with any record of the same shape.

```geng
type alias Item =
    { name : String
    , priceCents : Int64
    }
```

## Conditionals

`if` is an expression, and every `if` has an `else`:

```geng
sign : Int -> String
sign n =
    if n < 0 then
        "negative"

    else if n == 0 then
        "zero"

    else
        "positive"
```

## Pattern matching

`when ... is` matches a value against patterns. The compiler checks that every
possible value is covered.

```geng
area : Shape -> Float
area shape =
    when shape is
        Circle { radius } ->
            Math.pi * radius * radius

        Rectangle { width, height } ->
            width * height

        Point ->
            0.0
```

Patterns can be literals, negative numbers included (`-1 ->`), constructors,
records, arrays and `_`, which matches anything:

```geng
describe : Array String -> String
describe args =
    when args is
        [] ->
            "no arguments"

        [ one ] ->
            "one argument: " ++ one

        _ ->
            "several arguments"
```

`as` names a whole value while also destructuring it:

```geng
when shape is
    (Rectangle { width }) as rect ->
        ...
```

Elm uses `case ... of`. Gren and Geng use `when ... is`.

## Fallbacks you mean

`meant Reason expression` marks a fallback that runs by design. Its value
is the expression's. The reason is a constructor with no arguments, from a
type of your own, and its variant needs a doc comment that says why:

```geng
type Reason
    = {-| what came from outside was short or missing -}
      FromOutside


firstWord : Array String -> String
firstWord words =
    when Array.first words is
        Just w ->
            w

        Nothing ->
            meant FromOutside ""
```

`meant` is allowed only as the whole value of a fallback: a `Nothing` or
`Err` branch, a `_` after `Just` or `Ok`, or the whole default of
`Maybe.withDefault`, `Maybe.withDefaultLazy` or `Result.withDefault`.
Anywhere else, or with a reason that has no doc comment, the build refuses
it.

A mark never turns a check off. `geng report proofs`, which lists every fallback
the compiler cannot prove never runs, shows a marked one with its reason's
words, and fails when a marked fallback can never run or a reason is used
by no mark.

## Local definitions

`let ... in` defines names that are visible only in the expression after `in`.
Definitions can have type annotations:

```geng
summary : Array Item -> String
summary items =
    let
        cents : Int64
        cents =
            total (Array.map .priceCents items)
    in
    "value " ++ inspect cents
```

A name cannot shadow another local or top-level name that is already in
scope. A definition may have the name of something an import exposes; in
that module the name means the definition.

## Classes and instances

`class` declares a set of operations, and `instance` implements them for a
type. A constraint arrow `=>` says that a function needs an instance:

```geng
class Eq a where
    eq : a -> a -> Bool

member : Eq a => a -> Array a -> Bool
```

For now, only the standard packages that ship with the toolchain can
declare classes and instances; opening this to all code may come later. Application code uses the
classes `core` provides: `Eq`, `Ord`, `Inspect`, `Num`, `Integral`,
`Fractional`, `Bits` and `Appendable`, and `Inbound`, `Outbound` and
`Migrate` for values that cross to Erlang or outlive an upgrade on the BEAM
([Types](@/reference/types.md#classes-and-constraints)). `class` and `instance` are contextual
keywords, so they can still be used as ordinary names elsewhere.

## Attributes

`@derive` asks the compiler for structural `Eq`, `Ord` or `Inspect` on an
abstract type. A type whose constructors are exposed gets them automatically.

```geng
@derive(Eq, Ord, Inspect)
type Sku
    = Sku { vendor : String, code : UInt32 }
```

`@extern` declares a function whose implementation is in the host language,
with one line per language. `@externPure` is the same for a function with no
effects. See [Interop](@/docs/interop.md).

```geng
@extern(js, "Time", "now")
nowWith : (Int64 -> posix) -> Task x posix
```

`@capability` marks a value, usually a permission, that only the application
may use. A dependency that tries to use it gets a compile error, so a library
can only touch the file system or the network if the application hands it a
permission.

`@affine` marks a custom type that holds an `Array.Builder`, so its values
are [used once](@/reference/affine-types.md). A record that holds one
needs no mark.

```geng
@affine
type Document
    = Document { title : String, body : Builder Line }
```

`@measure` declares a function that a refinement's condition may call. Its
body is one `when` over its one argument, and the compiler reads what it
says of each constructor. See
[Measures](@/reference/refinement-types.md#measures) for its rules.

```geng
@measure
isEmpty : Shape -> Bool
isEmpty s =
    when s is
        Empty ->
            True

        _ ->
            False


side : (s : Shape where not (isEmpty s)) -> Int
```

`@candidate` turns an annotated value's refinements into questions: each is
checked and reported, and one the compiler cannot prove refuses nothing. It
is for trying a condition out before relying on it. A candidate must refine
something, may not be exposed, and nothing may name it, so no code ever
relies on what it could not prove.

```geng
@candidate
halfFull : Ring -> (same : Ring where same.size <= 4)
halfFull r =
    r
```

`@prim` and `@inline` exist only in `core`: one binds a value to one of the
compiler's primitives, the other asks for a function to be inlined. Either
anywhere else is a compile error.

`taken` is not an attribute but a word before an argument's name in a
signature, `(taken b : Builder a)`. It is only special there, so `taken` can
still be used as an ordinary name.

## Elm and Gren keywords that Geng does not have

- `case` and `of` are Elm's; Geng uses `when` and `is`.
- `port` is an ordinary name. `port module` and `effect module` are refused,
  with a message pointing to `@extern` and `Source`.
- `infix` is not available outside `core`. See [Operators](@/reference/operators.md).

New keywords are only added in major versions, with a tool to migrate code
that used the word as a name.
