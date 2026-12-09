+++
title = "Testing every order: Geng.Explore"
description = "Run a state machine through every order its steps can come in, and get the shortest way to a broken rule."
weight = 55
+++

Some bugs show up only when things happen in an unlucky order: two people
book the last seat at once, a message is lost just as a retry gives up, a
process dies between two writes. A unit test checks the orders you thought
of. A fuzz test samples some at random. `Geng.Explore` tries all of them.

You describe your program as a state machine: a state, the choices open at
it, and a step that takes a choice. `Geng.Explore` runs the step on every
choice from every state it reaches, breadth first. If a step breaks a rule,
the test fails with the shortest list of steps that gets there. This is what
a model checker such as TLA+'s TLC does, but here the steps are your real
Geng functions, not a separate model of them, and the search runs inside
`geng test`.

## Adding it

`Geng.Explore` is in the package `github.com/geng-language/explore`. It is
pure Geng with no platform code, so it runs wherever your tests do. Add it
to the `geng.toml` of the project that holds your tests:

```toml
[dependencies]
"github.com/geng-language/explore" = "0.2.0 <= v < 0.3.0"
```

Nothing is published yet (see [Status](@/docs/status.md)). Until it is,
point `[sources]` at a checkout of Geng's repository, where the package is
`packages/explore`:

```toml
[sources]
"github.com/geng-language/explore" = { path = "../geng-lang/packages/explore" }
```

## A first machine: the last seat

One seat is left, and two people, Ann and Bo, want it. Each person first
looks to see whether a seat is free, then books it. Those are two separate
steps, as they would be on a web page that shows the seat and then takes a
click.

The state holds the number of seats, where each person is, and the steps so
far, so that a failure can say how it got there:

```geng
type Place
    = Browsing
    | Seen
    | Done


type Choice
    = Look Int
    | Book Int


type alias Node =
    { seats : Int
    , people : Array Place
    , steps : Array String
    }


start : Explore.Stepped Node
start =
    { node = { seats = 1, people = [ Browsing, Browsing ], steps = [] }
    , broken = Nothing
    }
```

The choices open at a state are what each person can do next. A person who
is browsing can look, one who has seen a seat can book it, and one who is
done can do nothing:

```geng
choicesAt : Node -> Array Choice
choicesAt n =
    n.people
        |> Array.indexedMap
            (\i place ->
                when place is
                    Browsing ->
                        [ Look i ]

                    Seen ->
                        [ Book i ]

                    Done ->
                        []
            )
        |> Array.flatten
```

The step takes a choice. It answers the new state and, if a rule broke,
what broke. Here the rule is that the seats never go below zero:

```geng
step : Choice -> Node -> Explore.Stepped Node
step choice n =
    let
        next =
            when choice is
                Look i ->
                    if n.seats > 0 then
                        moved i Seen (name i ++ " sees a seat") n

                    else
                        moved i Done (name i ++ " sees none left") n

                Book i ->
                    moved i Done (name i ++ " books it") { n | seats = n.seats - 1 }
    in
    { node = next
    , broken =
        if next.seats < 0 then
            Just ("the seats went to " ++ String.fromInt next.seats)

        else
            Nothing
    }


moved : Int -> Place -> String -> Node -> Node
moved i place said n =
    { n | people = Array.set i place n.people, steps = Array.pushLast said n.steps }


name : Int -> String
name i =
    when i is
        0 ->
            "Ann"

        _ ->
            "Bo"
```

Then the machine itself, and a test that runs it:

```geng
machine : Explore.Machine Node Choice
machine =
    { limit = 10000
    , split = \n -> { kept = n, copy = n }
    , open = choicesAt
    , step = step
    , key = keyOf
    , ended = \n -> Array.isEmpty (choicesAt n)
    , steps = .steps
    }


keyOf : Node -> String
keyOf n =
    String.fromInt n.seats ++ " " ++ String.join "," (Array.map placeKey n.people)


placeKey : Place -> String
placeKey place =
    when place is
        Browsing ->
            "b"

        Seen ->
            "s"

        Done ->
            "d"


holds : Explore.Found -> Expect.Expectation
holds found =
    when found.broken is
        Just b ->
            Expect.fail (b.what ++ ", after:\n    " ++ String.join "\n    " b.steps)

        Nothing ->
            Expect.pass


suites : Array Suite
suites =
    [ Test.suite
        { name = "Booking"
        , setUpSuite = Test.noSuiteFixture
        , tearDownSuite = Test.noTearDown
        , setUp = Test.noFixture
        , tearDown = Test.noTearDown
        , tests =
            [ Test.pure "two people never book the last seat twice" <| \_ ->
                holds (Explore.breadthFirst machine start)
            ]
        }
    ]
```

The test module imports `Expect`, `Test exposing (Suite)` and
`Geng.Explore as Explore`. `geng test` finds it as it finds any module that
exposes `suites` (see [Arranging a repository](@/docs/repositories.md)).
It fails:

```
=== FAIL: Booking / two people never book the last seat twice ===
the seats went to -1, after:
    Ann sees a seat
    Bo sees a seat
    Ann books it
    Bo books it
```

Both people saw the seat before either booked it. This is a
check-then-act race, and the search found it as four steps. Because the
search is breadth first, no shorter way to the failure exists.

The fix is for the booking to check again, as a server does when it handles
the booking request:

```geng
                Book i ->
                    if n.seats > 0 then
                        moved i Done (name i ++ " books it") { n | seats = n.seats - 1 }

                    else
                        moved i Done (name i ++ " finds it gone") n
```

Now the test passes. `Explore.breadthFirst machine start` answers
`{ broken = Nothing, states = 8 }`: every order was tried, and eight
distinct states were reached where someone still had a move to make.

## The machine, field by field

`Explore.Machine node choice` is a record of functions. `node` is your state
type and `choice` your choice type.

| field | what it gives |
|---|---|
| `limit` | the most states to visit. A search that passes it fails, with a message saying it did not finish, so a test never passes on a search that stopped early |
| `split` | the state, and a copy of it to step from. For a state that is a plain value, give `\n -> { kept = n, copy = n }` |
| `open` | the choices open at a state, in the order to try them |
| `step` | a choice taken at a state: the state it leads to, and `Just` what broke, if a rule did |
| `key` | a string that tells states apart (see below) |
| `ended` | whether a state is finished. A finished state is checked but not stepped further |
| `steps` | the steps that led to a state, for the failure message |

The rules live in `step`. Check whatever must always be true after each
step there, and answer `Just` a sentence saying what broke. The search
stops at the first broken rule it reaches, so the report is always the
shortest way there.

## Choosing the key

The search visits each state once. Two states with the same key count as
one, and the second is not stepped again. So the key must hold everything
that decides what can happen next, and nothing that does not.

- **Leave the steps out.** The steps differ for every path to a state. With
  them in the key, no two paths would ever meet, and the search would try
  every path separately. In the example, `keyOf` uses the seats and the
  places, not `steps`.
- **Leave counters and clocks out.** A retry count or a timestamp makes
  every turn round a loop a new state, and a search that should end at a
  few hundred states runs into its `limit`. A retry is better written as
  two choices, try again or give up, as below.
- **Leave nothing out that matters.** If two states that can behave
  differently share a key, the second is never explored, and a bug that
  only it leads to is missed. This is the one mistake that makes the search
  pass when it should fail. It happened while this page was being written:
  the retry example below gained a `gaveUp` field that was not added to the
  key, so the state after the request was dropped looked like the start
  state, was never examined, and a test that should have failed passed.

## Something good happens: `eventually`

`breadthFirst` checks that nothing bad ever happens. Sometimes you need the
opposite: that something good always happens in the end. A request gets an
answer, a lock is released, a window closes. `Explore.eventually` checks
that.

Here a client sends a request over a network that may lose it. When it is
lost, the client sends it again:

```geng
type Choice
    = Send
    | Drop
    | Deliver


type alias Node =
    { inFlight : Bool
    , answered : Bool
    , steps : Array String
    }


choicesAt : Node -> Array Choice
choicesAt n =
    if n.answered then
        []

    else if n.inFlight then
        [ Deliver, Drop ]

    else
        [ Send ]
```

You tell `eventually` what is owed at each state, by name:

```geng
owed : Node -> Array String
owed n =
    if n.answered then
        []

    else
        [ "an answer" ]
```

`eventually` fails if the steps can end with something owed, or can go round
a cycle for ever with it owed. The second needs care. As written, the
network could drop every request for ever. That is a real possibility,
but it is not usually the question you want answered. Fairness says which
endless runs to ignore:

- **Weak fairness**, `weak = Just actor`: the actor cannot be ready to move
  at every state of a cycle and never move. A process's own steps are
  weakly fair.
- **Strong fairness**, `strong = Just event`: the event cannot be open again
  and again round a cycle and never be taken, even if it is not open at
  every state. A timeout, or a delivery that has to succeed in the end, is
  strongly fair.
- **`Explore.unfair`**: a choice that may never come. The world's choices
  are unfair: a message lost, a process killed.

With the delivery only weakly fair:

```geng
weakly : Choice -> Explore.Fairness
weakly choice =
    when choice is
        Send ->
            { weak = Just "client", strong = Nothing }

        Deliver ->
            { weak = Just "network", strong = Nothing }

        Drop ->
            Explore.unfair
```

```geng
Explore.eventually { machine = machine, owed = owed, fairness = weakly } start
```

the test fails:

```
"an answer" is owed for ever: 2 states go round without it, every actor that can move moving, after:
    (then, round and round:)
    the client sends
    the network drops it
```

Delivery is open only while a request is in flight, and not after it is
dropped. So a network that is merely weakly fair can drop every request for
ever. To say that a request sent again and again is delivered in the end,
make delivery strongly fair:

```geng
strongly : Choice -> Explore.Fairness
strongly choice =
    when choice is
        Deliver ->
            { weak = Just "network", strong = Just "delivery" }

        _ ->
            weakly choice
```

Now the same check passes, over 2 states. If the client sent only once, it
would fail even so, with `"an answer" is owed where the steps end`: once
the request is dropped, nothing can bring the answer.

`eventually` keeps the graph of every state it reaches, which
`breadthFirst` does not. On puritty's largest machine it took 15.3 s where
`breadthFirst` takes 14.2 s.

## States that hold builders

A state is stepped once for each choice open at it. Each step must start
from the same state, so `step` is given a copy, which it may change. A state
made of plain values (records, arrays, dictionaries) is its own copy, which
is why `split` above is `\n -> { kept = n, copy = n }`.

A state that holds an [`Array.Builder`](@/docs/builders.md) is written in
place. Its `split` must copy the builder, so that one step's writes are not
seen by the next. The ownership checker refuses a `split` that hands the same
builder to both.

## What to put in the choices

The choices are where the bugs come from, so include the ones the real world
makes:

- **The order of independent events.** Two processes' next steps, or
  messages arriving in a different order.
- **Failures.** A disk write that fails, a connection that closes, a process
  killed between two steps. Give each a choice, and limit how many can
  happen in one run with a counter in the state, so the search stays finite.
- **The user's actions,** including the impatient ones: a second click, a
  closed tab.

Each choice multiplies the number of states. If two orders cannot lead to
different results, offering only one of them in `open` keeps the search
small. Start with two or three actors and small numbers, as in the example.
Both of puritty's bugs in the next section showed up with three processes.

## In practice

puritty, a terminal emulator written in Geng, runs its saved-window files
through `Geng.Explore`. Several puritty processes start, end, crash and
restore windows at once, and the file system may fail. Each of 18
scenarios is a test: the largest reaches about 84,000 states, and all 18
run in about 40 seconds on Node.js. The search found a race in which a
window forgetting its files could remove a lock another process had just
taken, and a lock file left behind when locking failed. Both were fixed,
and the tests now fail if either comes back.

The [Story Point Saloon](https://github.com/gilramir/story-point-saloon), a
planning-poker example, explores its room in the same way. Five pages join,
leave, take over each other's tabs and vote, and the search found a round
that never finished when everyone left and a voter came back.

## When to use TLA+ instead

`Geng.Explore` checks your code as it is, which needs the code to be a
step function. If the protocol is still being designed, or its steps are
spread across processes and effects rather than one function, a TLA+
specification is often quicker to write and to change. You can check the
design there first, then build it as a Geng step function and test that
with `Geng.Explore`.
