+++
title = "Types"
description = "Built-in types, records, custom types, type aliases, function types, classes and type inference."
weight = 40
+++

## Numbers

Geng's numeric types have the same size and behavior on every platform.

| Type | Size | Notes |
|---|---|---|
| `Int` | 32-bit signed | the default for integer literals |
| `Int64` | 64-bit signed | |
| `UInt32` | 32-bit unsigned | |
| `UInt64` | 64-bit unsigned | |
| `Float` | 64-bit IEEE 754 | the default for literals with a decimal point |
| `Float32` | 32-bit IEEE 754 | |
| `Int8`, `UInt8`, `Int16`, `UInt16` | 8 and 16 bits | for binary formats and interop |
| `BigInt` | any size | an integer with no width; see [below](#bigint) |
| `BigDecimal` | any size | an exact decimal; see [below](#bigdecimal) |

### Literals

`42` is an `Int` and `1.5` is a `Float` unless the context says otherwise. A
type signature or an expression annotation picks another type:

```geng
timeout : Int64
timeout =
    30000

mask =
    (0xFF : UInt32)
```

A literal that does not fit its type is a compile error.

### Arithmetic is total

No arithmetic operation crashes:

- **Integer overflow wraps**, for every fixed-width integer type. A `BigInt`
  has no width, so it never wraps.
- **Integer division by zero is `0`**: `x // 0 == 0`, and `remainderBy 0 n == n`.
- **Shifts** by more than the width are clamped.
- **Lossy conversions saturate**: converting a value too large for the target
  type gives the largest value the target can hold.
- **Floats** are IEEE 754 on every platform, including infinity and NaN.

### BigInt

A `BigInt` is an integer of any size, for values no fixed width promises to
hold: 128-bit identifiers, hashes, a count that must not wrap. It is each
platform's own big integer (JavaScript's `BigInt`, the BEAM's integers, and
a native implementation), so it behaves the same everywhere.

`+`, `-`, `*`, `//`, `modBy`, `remainderBy` and the comparisons work on it
as on any integer, and a literal of any size can be one:

```geng
limit : BigInt
limit =
    340282366920938463463374607431768211456

next : BigInt -> BigInt
next a =
    a * 2 + 1
```

The `BigInt` module has the rest: conversions to and from `Int`, `Int64`,
`Float` and strings in any base; division that answers a `Maybe` for a zero
divisor (`quotBy`, `remainderBy`, `divBy`, `modBy`), beside `//` and `modBy`'s `0`; and
bits, read as two's complement of unbounded width, so `complement 5 == -6`.
A width is a question you ask of a value, not a property it carries:
`BigInt.maskTo 64 x` is what `x` looks like as a `UInt64`,
`BigInt.toSigned 64 x` as an `Int64`, and `BigInt.fitsUnsigned 128 x` says
whether it fits 128 bits. A width can also be a
[refinement](@/reference/refinement-types.md),
`(a : BigInt where 0 <= a && a < 2 ^ 128)`.

### BigDecimal

A `BigDecimal` is an exact decimal number, a `BigInt` and a count of
decimal places, for money and other values a `Float` cannot hold exactly.
`add`, `subBy` and `mul` keep every digit. `divBy` divides exactly or
answers `Nothing`, for a zero divisor or a quotient that never ends, as
`1 / 3` does. Only `divByTo` and `roundTo` round, and they take the number
of places and a `Rounding` (`HalfEven`, `HalfUp`, `Floor`, ...). It is not a member of `Num`, so its arithmetic is
the `BigDecimal` module's functions rather than the operators:

```geng
import BigDecimal exposing (BigDecimal)


threeTenths : Maybe String
threeTenths =
    BigDecimal.fromString "0.1"
        |> Maybe.map (\d -> BigDecimal.add d (BigDecimal.add d d) |> BigDecimal.toString)
        -- Just "0.3"
```

### Float equality and ordering

Float `==` and `compare` are defined so every value equals itself: `nan ==
nan` is `True`, `-0.0 == 0.0` is `True`, and NaN sorts after every other
float. That makes floats usable as `Dict` keys.

### Transcendental functions

`Math`'s `sin`, `cos`, `tan`, `asin`, `acos`, `atan`, `atan2` and
`logBase`, and `^` on a `Float`, are written in Geng, as a port of fdlibm,
the library behind Java's `StrictMath`. They give bit-for-bit the
same result on every platform. They are slower than the platform's own math
library, which matters in tight numeric loops.

## Other built-in types

| Type | Notes |
|---|---|
| `Bool` | `True` or `False` |
| `Char` | a Unicode codepoint |
| `String` | a sequence of codepoints; see below |
| `Array a` | a flat, immutable array |
| `Maybe a` | `Just a` or `Nothing` |
| `Result e a` | `Ok a` or `Err e` |
| `Dict k v`, `Set a` | keys may be any `Ord` type |
| `Bytes` | binary data |
| `Task x a` | an effect that fails with `x` or succeeds with `a` |
| `{}` | the empty record, used where there is no meaningful value |
| `Never` | a type with no values; `Task Never a` cannot fail |

### Strings

A `String` never contains invalid Unicode. Its API works in codepoints:
`String.length` counts codepoints, and indexes are codepoint indexes. String
`compare` is codepoint order. Grapheme clusters, case mapping and whitespace
use tables from a fixed Unicode version (17.0.0), so they behave the same
everywhere. `Bytes.fromString` always produces UTF-8.

## Records

```geng
type alias Point =
    { x : Float, y : Float }

origin : Point
origin =
    { x = 0.0, y = 0.0 }

moveRight : Float -> Point -> Point
moveRight dx point =
    { point | x = point.x + dx }
```

`{ point | x = ... }` produces a new record; the original is unchanged. `.x`
on its own is a function that reads the field: `Array.map .x points`.

Extensible record types describe any record that has at least some fields:

```geng
getName : { r | name : String } -> String
getName record =
    record.name
```

## Custom types

```geng
type Shape
    = Circle { radius : Float }
    | Rectangle { width : Float, height : Float }
    | Point
```

Each constructor takes zero or one argument; use a record when you need
several fields. Custom types can take type parameters (`type Tree a = ...`)
and can be recursive.

If a module exposes a type without its constructors (`exposing (Shape)`
rather than `exposing (Shape(..))`), other modules cannot build or inspect
its values directly. This is how a module enforces rules about what a valid
value is.

## Type aliases

`type alias` names a type. It does not create a new one, so a `Point` and a
`{ x : Float, y : Float }` are interchangeable.

An alias can also name a [refinement](@/reference/refinement-types.md). `core`'s `Basics`
has `Nat`:

```geng
type alias Nat =
    (n : Int where 0 <= n)
```

A refined alias goes where a signature names a value, in a field of a
record written there (`{ count : Nat } -> Int`), in a field of a type
alias's record, or as a variant's whole argument. In a signature it may
also be the element of an `Array`, a builder or a `Set`, the payload of a
`Maybe`, or a `Dict`'s key or value: `Array Nat -> Int`, `Maybe Nat`,
`Dict String Nat`. Anywhere else, such as an expression or the type
argument of a `Result`, it is an error, since nothing there is checked.

An alias over a record states a rule about its fields, on the fields or on
the whole record. These two are the same type:

```geng
type alias Move =
    { items : Array Item
    , index : Int where 0 <= index && index < Array.length items
    }

type alias Move =
    (m : { items : Array Item, index : Int } where 0 <= m.index && m.index < Array.length m.items)
```

Such an alias is a *type invariant*: its rule holds of every record of its
type, so it goes anywhere a type does, `Maybe Move` and `Array Move`
included. The compiler checks the rule wherever a record of that type is
built or updated, and knows it wherever one is read. Two refined aliases of
one record shape are an error, and so is a function generic in its record
(`{ r | index : Int } -> ...`) that writes a field a rule reads.

## Function types

`a -> b -> c` is a function that takes an `a` and a `b` and returns a `c`.
Functions are curried: giving it only an `a` returns a function `b -> c`.

## Refinement types

A signature's argument or result may carry a condition, `(i : Int where 0 <= i)`,
which the compiler proves. See [Refinement Types](@/reference/refinement-types.md).

## Affine types {#affine-types}

`Array.Builder`, and any type that holds one, is used once and written in
place. See [Affine Types](@/reference/affine-types.md).

## Classes and constraints

A constraint says that a type variable must support some operations:

```geng
largest : Ord a => Array a -> Maybe a
```

The classes available are:

| Class | Provides | Instances |
|---|---|---|
| `Eq` | `==`, `/=` | derived for most types |
| `Ord` | `compare`, `<`, `>`, `<=`, `>=` | derived for most types |
| `Inspect` | `inspect` | derived for most types |
| `Num` | `+`, `-`, `*`, `^`, `negate`, `fromInt` | every numeric type but `BigDecimal` |
| `Integral` | `//`, `divFloor`, `remainderBy`, `modBy` | integer types, `BigInt` included |
| `Fractional` | `/`, `isNaN`, `isInfinite`, `fromFloat` | `Float`, `Float32` |
| `Bits` | `and`, `or`, `xor`, `complement`, shifts, `popCount` | the fixed-width integer types; `BigInt` has its own in its module |
| `Appendable` | `++` | `String`, `Array a` |
| `Inbound`, `Outbound` | checking a value that comes from Erlang, converting one that goes to it | every type, without asking |
| `Migrate` | reading a value an earlier build made, across an upgrade on the BEAM | every type, without asking |

`Eq`, `Ord` and `Inspect` are derived structurally for every type whose
constructors are visible. An abstract type asks for them with
`@derive(Eq, Ord, Inspect)`, or its module writes an instance when the
structural answer would be wrong, as `Dict` and `Set` do. Functions have no
`Eq` instance, so comparing two functions is a compile error.

Classes take exactly one type parameter. There are no higher-kinded types, so
there is no `Functor` or `Monad`.

## Type inference

The compiler infers every type, so annotations are optional. Annotating
top-level definitions is still good practice: it documents the code and
gives better error messages.

Two rules affect numeric code:

- **Defaulting.** A numeric type variable that nothing determines becomes
  `Int`, or `Float` if it needs `Fractional`. Any other unresolved constraint
  is an error.
- **Unannotated values are not polymorphic over numbers.** `zero = 0` takes
  the type of its first use. Write `zero : Num a => a` to keep it general.

There is no polymorphic recursion and there are no higher-rank types. This is
what lets the compiler generate a specialized copy of every polymorphic
function for each type it is used at, which is how the native backend lays
out records as C structs.
