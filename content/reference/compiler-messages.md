+++
# Outline only: left out of the site until it is written.
draft = true
title = "Compiler messages"
description = "How to read Geng's error messages, and a catalog of common ones."
weight = 60
+++

> [!NOTE]
> Outline only.

## Reading a message

- Anatomy of a message: title, location, the offending code, explanation, hint.
- Geng has errors and no warnings: why, and where `geng report proofs` and the
  opt-in reports stand in for them.
- Machine-readable output for editors and CI.

## Catalog

- One entry per message: the message title, a minimal program that triggers it,
  why it happens, and how to fix it.
- Grouped by phase:
  - Parsing (indentation, missing `else`, unbalanced brackets).
  - Names and imports (unknown name, ambiguous import, module not found, import cycle).
  - Types (type mismatch, infinite type, missing annotation where required).
  - Classes (no instance, e.g. `==` on functions; ambiguous numeric type).
  - Pattern matching (missing cases, redundant cases).
  - Records (missing field, unknown field, update of a non-record).
  - Targets and runtimes (`EXTERNS DO NOT SERVE THE TARGET`, `INCOMPATIBLE RUNTIME`, `NO BACKEND FOR THE TARGET`).
  - Refinements: writing one (`BAD REFINEMENT`, `MISPLACED REFINEMENT`,
    `NONLINEAR REFINEMENT`, `UNKNOWN NAME IN REFINEMENT`,
    `NO SUCH FIELD IN A REFINEMENT`, `NOT A MEASURE`, `UNUSED NAME`) and
    proving one (`CANNOT SHOW A REFINEMENT`, `CANNOT DECIDE A REFINEMENT`,
    `ARITHMETIC MAY WRAP`). The proving errors list each fact the compiler
    had and values that break the condition; see
    [When a refinement does not hold](@/docs/intro-to-refinement-types.md#when-a-refinement-does-not-hold).
  - Ownership (`OWNERSHIP`): an affine value, such as an `Array.Builder`,
    used twice. The message points at both uses and says what to write
    instead; see
    [When it is refused](@/docs/builders.md#when-it-is-refused).
  - Capabilities (`CAPABILITY IN A DEPENDENCY`).
  - Refused Gren constructs (`port module`, `effect module`, `exposing (..)` as `EXPOSING EVERYTHING`).
  - Packages (dependency conflicts, invalid project file, `DEBUG IN A PACKAGE`, `DEBUG IN A DEPENDENCY`).

## Coming from other languages

- Common first-week mistakes from Python, Go and C++ users, and the messages they produce.

### Open questions

- Does each message have a stable code (e.g. `G0123`) that entries can be keyed by?
