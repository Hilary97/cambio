# Cambio — iPhone

Native SwiftUI port of [`app-cambio`](../app-cambio): a counter change calculator for
Mexican pesos. Enter the total to charge and the cash received; the app shows the change
and the exact notes and coins to hand back. `Dividir cuenta` splits the total into equal
shares, one per person, with each person's own cash and change.

The total can also be built out of several prices without leaving the app: `÷`, `×`, `−`,
`+` and `=` sit above the digits and act on the total. `+` and `−` read what you type as
pesos, `×` and `÷` read it as a number of times, everything stays in whole centavos, and a
division rounds down so the centavos stay in the till. A result that cannot be handed over
— a division by zero, a negative amount, an amount too long for the field — is refused
out loud and never replaces the total.

No network, no database, no analytics: the whole app is local and works offline.

## Layout

```
CambioApp.xcodeproj/        iOS app target (Xcode 16 or newer)
CambioApp/
  Cambio.swift              @main entry point
  Views/                    SwiftUI screen and components
  Assets.xcassets/          app icon: a peso sign inside an exchange ring
CambioKit/                  Swift package: the domain, macOS-compatible, no SwiftUI
  Sources/CambioCore/
    Money.swift             parsing, formatting, rounds, quick cash
    Calculator.swift        the arithmetic behind the operator keys
    Change.swift            denomination ladder and greedy breakdown
    Payment.swift           one payment status for every readout
    Split.swift             people count and the exact even split
    CambioStore.swift       keypad, targets, captures, charge/undo
    CambioCopy.swift        every user-facing string and derived label
  Tests/CambioCoreTests/    swift-testing suites
odd/tasks/port-cambio-iphone.md   specs, tasks and log of this port
tools/refresh-signing.sh    re-signs and reinstalls before the profile expires
tools/com.hilary.cambio.refresh.plist   the daily LaunchAgent that runs it
```

The split between `CambioKit` and `CambioApp` is on purpose: everything that can be wrong
about money, splitting and wording is a plain Swift module with tests that run without
Xcode. The app target only draws.

## Requirements

- Xcode 16 or newer with an iOS 17+ simulator or device.
- On the target's *Signing & Capabilities*, pick your team: `PRODUCT_BUNDLE_IDENTIFIER` is
  `com.hilary.cambio` and signing is automatic.

## Run it

```bash
open CambioApp.xcodeproj
```

Select the `CambioApp` scheme and run. The target consumes `CambioKit` as a local package,
so the first build resolves it automatically.

## Keeping the app alive

A free *Personal Team* issues a provisioning profile that expires **7 days** after it is
created. When it does, the app stays on the phone but refuses to open until it is signed
again. The certificate lasts a year; the profile is what dies.

`tools/refresh-signing.sh` handles it. The subtlety it exists for: **rebuilding does not
extend anything.** While the cached profile is still valid Xcode reuses it, so the expiry
date never moves no matter how often you install. The script therefore drops the cached
profile for `com.hilary.cambio`, rebuilds with `-allowProvisioningUpdates` so Apple issues a
fresh window, installs, and relaunches.

It decides on its own whether a refresh is due, with a two-day margin, and records what
reached the *device* rather than what was built — a failed install retries the next day
instead of looking like success. That makes running it daily both cheap and safe.

Install the agent once:

```bash
cp tools/com.hilary.cambio.refresh.plist ~/Library/LaunchAgents/
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.hilary.cambio.refresh.plist
launchctl enable gui/$(id -u)/com.hilary.cambio.refresh
```

Run it by hand, or force a refresh regardless of the schedule:

```bash
tools/refresh-signing.sh            # refreshes only when due
tools/refresh-signing.sh --force    # refreshes now
```

Status is one line of log:

```bash
tail -3 .build-device/logs/refresh.log
cat .build-device/refresh-state     # <expiry epoch> <device UDID>
```

What it needs, and when it will not be enough:

- The Mac has to be awake and on the same network as the iPhone, or the phone has to be
  plugged in. The build needs nothing but the Mac; only the install talks to the phone, and
  it wants the phone unlocked.
- A free account allows three sideloaded apps and ten App IDs a week. If Apple starts
  refusing new profiles, wait a week or delete unused profiles in the developer portal.
- The app is signed for *development*, so it is not a substitute for a paid membership: it
  keeps the app alive daily, it does not make it permanent.
- Prove it works at any time by checking that the date moved: `--force` twice ten minutes
  apart should report two expiry times ten minutes apart.

## Verify

The domain runs with the Command Line Tools alone (no Xcode needed):

```bash
cd CambioKit
swift test -Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
```

The `-plugin-path` flags are only needed when the toolchain has no Xcode: without them the
Compiler refuses to load the `swift-testing` macros. With Xcode installed, `swift test` is
enough. The same suites run from Xcode with ⌘U.

## Behaviour carried over from the web app

- **Centavos everywhere.** Amounts are `Int` centavos; no float touches the arithmetic.
- **Typed amounts.** `parseAmount` accepts `1500`, `$1,500`, `1500.5`, `1,500.50`, `1.500`
  (1500), `1,50` (1.50), `0.05`, `0.` (0) and `12,5,` (1250), and rejects `abc`, `-100`,
  `1.2345`, `1,,500`, `12,3456`. `formatCents` prints `$1,500.50`, always two decimals,
  sign before the symbol.
- **Keypad only.** The amount cards are read-only buttons: tapping one points the keypad
  at it, so the system keyboard never covers the screen. Four columns, laid out like a
  calculator: digits on the left, the two erasing keys (`⌫` and 🗑) in the right column, `00`
  under them so `15` becomes `1500` in one tap, and a `0` that owns the bottom row. Twelve
  digits, two fraction digits, and a backspace that repeats while held (~11 digits a second)
  so a long amount never costs a tap per digit; and no decimal separator key: a cashier types whole pesos, so
  cents only reach a field through `Exacto` or a round when a split share has them. The bottom
  row pairs the `0` with a green key: on a split bill it is `Cobrar` (charges the account in
  front of you and moves to the next pending one, dimmed while the share is uncovered), and on
  a single bill it is `Recibido`, which hands the keypad from the total to the cash.
- **Answering keys.** Every key, chip and action button shrinks slightly while pressed and
  the keypad gives a light tap, so a missed or doubled tap is felt instead of guessed. A
  charge answers with a success tap.
- **Breakdown.** Bills 1000/500/200/100/50/20 and coins 20/10/5/2/1/0.50/0.20/0.10/0.05,
  greedy and descending. The change is rounded *down* to the whole peso first — the cents left
  behind stay in the store — so no coin below a peso is ever handed back, and the panel says
  what it was rounded from and where the cents went. A short payment is the missing amount,
  never a negative change, and it is never rounded.
- **Split bill.** 1 to 50 people by a `−`/`+` stepper, no numeric field, so an invalid
  count is unreachable. The leftover centavos go to the first people: the shares always add
  up to the total. `Cobrar` locks the row, `Deshacer` reopens it, and the status line names the
  person the keypad points at (`Vuelto · Persona 2`) with the tally under it, while the panel
  keeps the change handed out so far. The loud number changes hands on its own, because it is
  read from the person under edit — no counter to reset. Editing the total or the count
  invalidates every capture, because each share has changed. A charged row collapses to one
  compact line, so a long split keeps the result panel on screen. `Exacto` and the quick-cash
  rounds act on the person the keypad points at and are computed from that person's share,
  never from the total, so each person's cash is one tap away.
- **Undoable clear.** `Nueva operación` clears at once and offers a five second undo in the
  panel; typing, changing the split or charging closes the window, because undoing then would
  throw the new sale away.
- **Pinned shell.** The one large number never scrolls: it lives in the status line, beside the
  two amount cards, followed by one compact line with the bills to hand over. On a split bill
  that number is the change of the person under edit, and once everyone is charged it becomes
  `VUELTO ENTREGADO` with the change that left the drawer. The keypad stays at the bottom; only
  the configuration, the people and the panel detail scroll.
- **Short chips.** The montos card draws `Exacto` plus the two nearest rounds, one row each
  with the fixed bills. It is a height rule, not a business rule: `Money.quickCashOptions`
  still knows every round, the card just cannot push the breakdown off the screen.
- **Fixed bills.** `SUMAR BILLETES` adds `+$50`, `+$100`, `+$200` or `+$500` on top of what
  was already received, so a customer hand-counting bills never types. It is the only amount
  in the app that is not derived from what was typed, which is why it keeps its own row and
  stays in the simple bill: on a split bill each person pays their own share.

### Deviations from the web app

- The status line does not show the connection indicator (`Sin conexión` / `Offline listo`):
  a native app never loses its own bundle, so the state would always read the same.
- On a split bill the second pinned card shows the person the keypad is pointing at, or the
  first person still pending when the keypad points at the total. The web app always has a
  person selected in that mode.
- The change is rounded to the nearest peso instead of reporting centavos the cashier cannot
  hand out. The web app kept the exact fraction and warned that no such coin exists; rounding
  answers that question instead of leaving it open.

## Money handling

`Money.parseAmount` mirrors the web rules exactly, including the two ambiguous cases: a
lone separator followed by exactly three digits groups thousands (`1.500` is 1500 pesos)
and one followed by one or two digits is decimal (`1,50` is 1.50 pesos). With both
separators the rightmost one is the decimal mark.

## Licence

Private project.
