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
`vendor/geng-language/explore`:

```toml
[sources]
"github.com/geng-language/explore" = { path = "../geng-lang/vendor/geng-language/explore" }
```

## A first machine: the last seat

### The program

The program under test is a ticket server's booking logic. The server keeps
one `Show` for each performance. A customer's web page asks the server how
many seats are left and, if any are, shows a Book button. A click on the
button sends a booking request. The server handles requests one at a time,
each with a pure function from the show as it stands:

```geng
module Booking exposing (Show, Answer(..), seatsLeft, book)


type alias Show =
    { seatsLeft : Int }


type Answer
    = Booked
    | SoldOut


{-| The page asks how many seats are left. -}
seatsLeft : Show -> Int
seatsLeft show =
    show.seatsLeft


{-| The customer clicked Book. -}
book : Show -> { show : Show, answer : Answer }
book show =
    { show = { show | seatsLeft = show.seatsLeft - 1 }, answer = Booked }
```

`book` trusts the page: a page shows the button only when a seat was free,
so `book` does not look again. Each request on its own is handled
correctly. The question is what happens when two customers' requests
interleave, and nothing in `Booking` itself can answer that.

### The test plays the customers

The test is a state machine around the server. Its state is the server's
`Show`, where each customer is, and the steps so far, so that a failure can
say how it got there. Two customers, Ann and Bo, want the last seat. Each is
browsing, has been shown a seat, holds a ticket, or has left:

```geng
type Place
    = Browsing
    | Shown
    | Holding
    | Left


type Choice
    = Look Int
    | Click Int


type alias Node =
    { show : Booking.Show
    , people : Array Place
    , steps : Array String
    }


seats : Int
seats =
    1


start : Explore.Stepped Node
start =
    { node = { show = { seatsLeft = seats }, people = [ Browsing, Browsing ], steps = [] }
    , broken = Nothing
    }
```

The choices open at a state are what each customer can do next. One who is
browsing can look, one who has been shown a seat can click Book, and one who
holds a ticket or has left is done:

```geng
choicesAt : Node -> Array Choice
choicesAt n =
    n.people
        |> Array.indexedMap
            (\i place ->
                when place is
                    Browsing ->
                        [ Look i ]

                    Shown ->
                        [ Click i ]

                    _ ->
                        []
            )
        |> Array.flatten
```

The step takes a choice and sends the customer's request to the real
`Booking` functions. It answers the new state and, if a rule broke, what
broke. The rule is about the whole system, not about one request: no more
people hold tickets than there were seats.

```geng
step : Choice -> Node -> Explore.Stepped Node
step choice n =
    let
        next =
            when choice is
                Look i ->
                    if Booking.seatsLeft n.show > 0 then
                        moved i Shown (name i ++ " is shown a seat") n

                    else
                        moved i Left (name i ++ " is shown none left") n

                Click i ->
                    let
                        handled =
                            Booking.book n.show
                    in
                    when handled.answer is
                        Booking.Booked ->
                            moved i Holding (name i ++ " books it") { n | show = handled.show }

                        Booking.SoldOut ->
                            moved i Left (name i ++ " is told it is sold out") { n | show = handled.show }

        holding =
            Array.length (Array.keepIf (\place -> place == Holding) next.people)
    in
    { node = next
    , broken =
        if holding > seats then
            Just (String.fromInt holding ++ " people hold tickets for " ++ String.fromInt seats ++ " seat")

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
    String.fromInt n.show.seatsLeft ++ " " ++ String.join "," (Array.map placeKey n.people)


placeKey : Place -> String
placeKey place =
    when place is
        Browsing ->
            "browsing"

        Shown ->
            "shown"

        Holding ->
            "holding"

        Left ->
            "left"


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
            [ Test.pure "no seat is sold twice" <| \_ ->
                holds (Explore.breadthFirst machine start)
            ]
        }
    ]
```

The test module, `Test.Booking`, imports `Booking`, `Expect`,
`Test exposing (Suite)` and `Geng.Explore as Explore`. `geng test` finds it
as it finds any module that exposes `suites` (see
[Arranging a repository](@/docs/repositories.md)). It fails:

```
=== FAIL: Booking / no seat is sold twice ===
2 people hold tickets for 1 seat, after:
    Ann is shown a seat
    Bo is shown a seat
    Ann books it
    Bo books it
```

Both pages showed the seat before either customer clicked. This is a
check-then-act race: the check (`seatsLeft`, on the page) and the act
(`book`, on the server) are separate requests, and another customer's
request can come between them. The search found it in four steps. Because
the search is breadth first, no shorter way to the failure exists.

The fix is in the program, not the test. `book` checks again when the click
arrives:

```geng
book : Show -> { show : Show, answer : Answer }
book show =
    if show.seatsLeft > 0 then
        { show = { show | seatsLeft = show.seatsLeft - 1 }, answer = Booked }

    else
        { show = show, answer = SoldOut }
```

Now the test passes. `Explore.breadthFirst machine start` answers
`{ broken = Nothing, states = 8 }`: every order was tried, and eight
distinct states were reached where someone still had a move to make. With
the two that end the run, these are all of them:

{% <booking_states> %}
Every state of the booking test, each the seats left and where Ann and Bo
are. The heavy path is the one the search reported. With the first `book`,
the two red clicks lead to two people holding one seat. After the fix, the
dashed green edges take their place: the second click is told the seat is
sold out.
{% </booking_states> %}

A unit test of `book` finds this only if someone thinks to call it with no
seats left, which the page was meant to make impossible. The search needs no
such thought: the bug is in an order of requests, and it tries every order.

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
  every path separately. In the example, `keyOf` uses the seats left and
  the places, not `steps`.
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
lost, the client sends it again. Unlike the booking test, this machine is a
model rather than a program's own functions: it stands for a client's retry
loop and the network, kept small to show how `eventually` works.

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

`Geng.Explore` and a [TLA+](https://lamport.azurewebsites.net/tla/tla.html)
model checker such as TLC both try every order of a system's steps. The
difference is what they run: `Geng.Explore` runs your program's own
functions, and TLC runs a specification, a second description of the system
written in TLA+.

**Use `Geng.Explore` when:**

- **The logic is a pure step function, or can be made one.** A request
  handler over a server's state, as `Booking` is above, a protocol's state
  machine, a component's modes. puritty's saved-window files and the
  Story-Point Saloon's room are explored this way.
- **You want the check to follow the code.** It is a test. When the code
  changes, the next `geng test` checks the new code, and nothing has to be
  kept in step by hand.
- **The states fit in memory.** The search keeps every state's key. Tens of
  thousands of states take seconds, and puritty's largest machine, about
  84,000, takes under 15 seconds on Node.js.

**Write a TLA+ specification when:**

- **The design is not code yet, or is about to change.** A specification of
  a few hundred lines is quicker to write and to change than the program,
  and TLC checks each version in seconds. Settle the design there, then
  build it.
- **The steps are spread across processes and effects.** `Geng.Explore`
  needs one step function that holds every actor's state. A server whose
  handlers do their work in `Task`s, send messages to each other, or are
  restarted by a supervisor is not one function. The Story-Point Saloon's
  server is such a system, and a TLA+ model of its pages, rooms and
  supervisor (223 lines) found three faults: two pages creating rooms at
  once could both pass the limit on rooms, a room never ended when the page
  that opened it closed before joining, and every room that ended stayed
  in its supervisor. All three are fixed.
- **Part of the system is not yours.** The network, the operating system's
  guarantees, a supervisor's restart rules: in a specification each is a
  few lines saying what it may do. In `Geng.Explore` it has to be code.
- **You need what a model checker adds.** TLC can treat interchangeable
  processes as one (symmetry), keep its states on disk and use many cores,
  and check any property TLA+'s temporal logic can state, where
  `Geng.Explore` checks rules after each step and `eventually`.
  [Apalache](https://apalache-mc.org/) checks some specifications
  symbolically, without listing their states.

**What a specification costs.** Nothing ties it to the code. When the two
drift apart, the specification still passes while the program fails, and
nobody is told. puritty keeps its specification of the saved-window files
honest by running the real step function on a thousand walks and checking
that each is a behaviour the specification allows.

A path that uses both: a specification while the design is open, then the
code as a step function, explored with `Geng.Explore`, which goes on
checking it as it changes. For a whole program whose effects run as `Task`s,
[`geng simulate`](@/docs/simulation.md) runs the real program, rather than a
step function, in a simulated world: a clock, a file system and child processes
whose order of events it searches.
