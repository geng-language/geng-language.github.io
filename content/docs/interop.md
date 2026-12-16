+++
title = "Interop"
description = "Calling host-platform code from Geng, and Geng from the host."
weight = 70
+++

Geng code reaches its host platform through `@extern` declarations. The
declaration is ordinary Geng with a real type. The implementation is an
ordinary file in the host's language.

{% <pure_boundary> %}
A Geng program is one pure space, and effects happen outside it. Tasks reach out through `@extern` declarations, which call code in the host language and bring the result back. Events come in through a [`Source`](@/docs/coming-from-elm-gren.md#programs-and-effects), a mailbox the outside world puts messages into.
{% </pure_boundary> %}

## Declaring an extern

```geng
@extern(js, "Time", "now")
@extern(erlang, "time", "now")
nowWith : (Int64 -> posix) -> Task x posix
```

- There is one line per host language: `js`, `erlang` and `c`.
- For `js` and `erlang`, the line names a module and a function. For `c` it
  names a symbol.
- The type is checked like any other Geng type.

**An extern returns a `Task`**, because host code can do anything. A function
that is known to be pure can be declared with `@externPure` instead, which
makes it easy to find every such promise in a codebase:

```geng
@externPure(js, "Hash", "sha256")
@externPure(erlang, "hash", "sha256")
sha256 : Bytes -> Bytes
```

An extern may also have an ordinary Geng body. A backend with an
implementation for its language calls that; any other backend compiles the
Geng body.

## Checking what comes back

A value coming back from host code is checked against the declared type
before Geng code sees it. On the BEAM every term is checked. On
JavaScript numbers, booleans, strings, `Bytes` and arrays of them are
checked, and an opaque handle is passed as it is. A value that does not match is reported at the
boundary, naming where it came in and what the type allows.

## JavaScript

An implementation file is a plain script at `src/Ext/<Module>.js`. A task
extern is a function that receives its arguments, then `succeed` and `fail`
callbacks. It completes once, and may return a function that cancels it:

```js
// src/Ext/Time.js
function now(millisToPosix, succeed, fail) {
  succeed(millisToPosix(BigInt(Date.now())));
}
```

Only JavaScript's own types cross: numbers, `BigInt`, strings, booleans,
`Uint8Array`, arrays of these, opaque handles and functions. To return a
Geng record or custom type, the extern takes a Geng function that builds it,
as `millisToPosix` does above.

## The BEAM

Geng values have fixed Erlang shapes, so Erlang code can use them directly:

| Geng | Erlang |
|---|---|
| record | map with atom keys |
| custom type | tagged tuple |
| `Array` | tuple |
| `Dict`, `Set` | map |

Beyond externs, the standard `beam` package covers OTP: a
Geng module can be a `gen_server` callback module started from an ordinary
Erlang child specification, and Geng code can call, cast to and monitor
Erlang processes.

## C

A `c` line names a C function, implemented in a file under the package's
`src/Ext/`, such as `src/Ext/shapes.c`. The build compiles each file with a
prototype generated from the Geng type of every row the program calls, so
a function with the wrong number of arguments or the wrong number types
does not compile.

A record or custom type crosses as a pointer, and C reads and makes it
through the generated header `geng_rows.h`. For each record a row takes or
answers, it has a maker that takes the fields in alphabetical order and a
reader for each field, named after the record's alias and module:

```geng
type alias Point =
    { x : Int, y : Int }


@externPure(c, "shapes_area")
area : Point -> Int
```

```c
#include "geng.h"
#include "geng_rows.h"

int32_t shapes_area(void *p) { return geng_Shapes_Point_x(p) * geng_Shapes_Point_y(p); }
/* and geng_Shapes_Point_new(x, y) makes one */
```

A custom type whose constructors are exposed has a constant for each
constructor, a `_tag` reader, and a maker and readers for each
constructor. `geng.h` has the helpers for strings, bytes and arrays:
`geng_bytes_length` and `geng_bytes_data` to read, `geng_string_from_utf8`,
`geng_bytes_from` and `geng_array_of_pointers` to make, and so on. Only the
makers, readers and helpers are promised; the structs behind them may
change between releases.

Below that, C is trusted. Every Geng value that is a pointer is `void *`
in the prototype, so passing a `String` where an `Array` was meant
compiles, and can corrupt memory. A number where a pointer belongs is
caught at the boundary and ends the program. Write a `c` implementation as
carefully as any C.

A package or native application names the C libraries it links in its
`geng.toml`. The build asks `pkg-config` for the flags of those it knows,
and links those listed under `libraries`, such as Windows' system
libraries, as `-l<name>`. An application with a window on Windows also
asks for the GUI subsystem, so that Windows opens no console beside it:

```toml
[native]
pkg-config = ["xcb", "xcb-render"]
libraries = ["gdi32", "user32"]
subsystem = "gui"
```

The same table takes a package's own flags: `include-directories` and
`library-directories`, relative to its `geng.toml`, and `c-flags`,
`cxx-flags` and `link-flags`, each element one argument:

```toml
[native]
include-directories = ["vendor/sdk/include"]
library-directories = ["vendor/sdk/lib"]
libraries = ["sdk"]
cxx-flags = ["-std=c++20"]
```

### C++

A file under `src/Ext/` ending in `.cpp`, `.cc` or `.cxx` is C++. The build
compiles it with the C++ compiler of the C compiler's family (`clang++`,
`g++` or `c++`), or the one `GENG_CXX` names, as C++17
unless `cxx-flags` says otherwise, and links the program with the C++
compiler. `geng.h` and `geng_rows.h` are C++ as well as C, so a C++ row
reads and makes records, strings and arrays as C does:

```cpp
#include <string>
#include "geng.h"
#include "geng_rows.h"

extern "C" void *shapes_label(void *p) {
    std::string s = std::to_string(geng_Shapes_Point_x(p)) + "," + std::to_string(geng_Shapes_Point_y(p));
    return geng_string_from_utf8(s.data(), s.size());
}
```

Each row is `extern "C"`. A C++ exception must not leave a row, since one
that does ends the program; catch it, and answer a `Task` row's with
`geng_fail`. And a Geng value is not kept in a C++ container while the row
makes another: the collector does not look in that memory. Make Geng values
straight into a Geng array instead.

The compiler runs on Linux, and builds Windows executables there too:
`geng make Main --platform=windows --output=app.exe` runs the mingw-w64
cross-compiler `x86_64-w64-mingw32-clang` and makes one static `.exe` for
Windows 10 and 11. A package whose C differs between the two keeps it in
`src/Ext/linux/` and `src/Ext/windows/`, and the build compiles the one
for its platform. `geng help native` has the details.

## Checked before building

A package's `@extern` lines decide which targets it can serve. If an
application refers to a module whose externs have no implementation for the
application's target, the build stops before generating code and names the
declarations that are missing.

## Calling Geng from C, Python and Go

A native build with `runtime = "host"` and no `main` is a shared library
with a generated C header. The functions one module exposes are its exports,
and C, Go and Python programs can load it:

- Every exported function returns a status code, and a failure inside Geng
  never aborts the host process. A crash in Geng code comes back as a
  status, with the reason readable from the library.
- Numbers cross directly. Records, custom types and functions cross as
  opaque handles, so the host's garbage collector and Geng's never share
  memory.
- Only functions with concrete types can be exported. A generic
  `map : (a -> b) -> Array a -> Array b` cannot be called from C, so a
  library exports the specific versions it needs.
- No `Task` crosses the boundary: exports are pure functions.
- Calls from any number of threads are taken one at a time, behind a lock,
  as Lua does.
- To load on other machines, build the library with the system's C
  compiler, so that it links only the system's C library.
