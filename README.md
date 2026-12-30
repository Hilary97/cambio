# Cambio — iPhone

Native SwiftUI port of [`app-cambio`](../app-cambio): a counter change calculator for
Mexican pesos. Enter the total to charge and the cash received; the app shows the change
and the exact notes and coins to hand back. `Dividir cuenta` splits the total into equal
shares, one per person, with each person's own cash and change.

Everything is on one screen, without scrolling: the two amounts, the answer, one strip that
follows what is being typed, and the keypad.

The total can also be built out of several prices without leaving the app: `÷`, `×`, `−`,
`+` and `=` sit above the digits while the total is being typed. `+` and `−` read what you type as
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
CambioWatch/                watchOS app target: the same change calculator, for the wrist
  CambioWatchApp.swift      @main entry point
  WatchRootView.swift       the whole screen: readout, the two amounts, keypad, Digital Crown
  WatchKeypad.swift         4x3 keypad; the only writer of an amount
  WatchStyle.swift          the watch palette: black canvas, no cards, no chips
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
tools/make-icon.swift       draws the app icon in the Solarized Osaka colours
tools/refresh-signing.sh    re-signs and reinstalls before the profile expires
tools/com.hilary.cambio.refresh.plist   the daily LaunchAgent that runs it
tools/tests/               the suite for that script, run in a sandbox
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

## En el Apple Watch

The watch app is not the phone screen shrunk. It is a pocket calculator: the change to hand
over on top, `Total a cobrar` and `Efectivo recibido` in the middle, the keypad below, and the
Digital Crown to move the amount the keypad points at by $10 a click. `Dividir cuenta` and the
operator keys stay on the phone, which is the only place they fit.

It is one watchOS target (`Watch App for iOS App`, watchOS 10 or newer) embedded in
`CambioApp.app/Watch/`, so the phone app carries it and iOS installs it on the paired watch
by itself:

1. Install `CambioApp` on the iPhone as usual.
2. Unlock the watch and keep it on the same network as the phone.
3. Open the **Watch** app on the iPhone. `Cambio` shows up under the installed list, or at the
   bottom under *Available Apps*. Install it from there.

The first install is the slow one; after that the watch app rides along every time the phone
app is installed.

To work on it alone, pick the `CambioWatch` scheme and a watchOS simulator as the destination.

**Money is an `Int`, and a watch `Int` can be 32 bits.** Apple Watch Series 4 to 8 and SE run
`arm64_32`, where `Int` is 32 bits, and reading an amount is `whole * 100 + fraction`. So
`Money.maxWholeDigits` is 12 on a phone and 7 on those watches (`$9,999,999.99`), and
`Money.maxCents` derives from it instead of being a second literal. On 64 bits the ceiling is
still `99_999_999_999_999`, the number it always was, so nothing on the phone changed.

**The watch carries its own provisioning profile.** Apple signs the watch app separately, so
it expires on its own date and stops opening on its own day. `tools/refresh-signing.sh`
therefore records the **shortest** of the two expiries: whichever profile dies first is the
one the daily job and the alerts warn about. A build with no watch content behaves exactly as
before.

## Keeping the app alive

A free *Personal Team* issues a provisioning profile that expires **7 days** after it is
created. When it does, the app stays on the phone but refuses to open until it is signed
again. The certificate lasts a year; the profile is what dies.

`tools/refresh-signing.sh` handles it. The subtlety it exists for: **rebuilding does not
extend anything.** While the cached profile is still valid Xcode reuses it, so the expiry
date never moves no matter how often you install. The script therefore moves the cached
profile for `com.hilary.cambio` aside and rebuilds with `-allowProvisioningUpdates` so Apple
issues a fresh window, installs, and relaunches.

Moved aside, not deleted: the profile goes to `.build-device/profiles-backup/` first. When
Apple cannot issue a new one — the usual cause is a vanished Apple ID account — the script
puts it back, builds with it and installs anyway, so the deploy still lands and the app keeps
working until the date it already had. It reports that as *not renewed*, exits non-zero and
retries the next day, instead of destroying the only profile on the machine.

It decides on its own whether a refresh is due, with a two-day margin, and records what
reached the *device* rather than what was built — a failed install retries the next day
instead of looking like success. That makes running it daily both cheap and safe.

Install the agent once:

```bash
cp tools/com.hilary.cambio.refresh.plist ~/Library/LaunchAgents/
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.hilary.cambio.refresh.plist
launchctl enable gui/$(id -u)/com.hilary.cambio.refresh
```

launchd reads the plist when it loads it, so copying a changed one over the installed copy
changes the file and nothing else. After editing the hour or the project path, reload it:

```bash
launchctl bootout gui/$(id -u)/com.hilary.cambio.refresh
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.hilary.cambio.refresh.plist
launchctl print gui/$(id -u)/com.hilary.cambio.refresh | grep -A4 calendarinterval
```

It fires once a day at **10:00** — `StartCalendarInterval` in the plist, and the script keeps
the same hour in `AGENT_HOUR` because that is what it uses to work out the day on which the
early alert is due. Both have to agree. Once the job is loaded launchd keeps it across
reboots; the state file, not the clock, is what decides whether a run has anything to do.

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

### Alerts: knowing before it breaks

Most days the agent has nothing to do and stays silent. Two alerts leave it — to the Mac as a
banner, and to the iPhone through [ntfy](https://ntfy.sh):

- **The day before.** On the last run whose *next* scheduled run already lands inside the
  refresh window, it says `mañana a las 10:00 toca re-firmar (perfil vence …)`. That is the
  moment to have the Mac awake and the iPhone unlocked on the same network. It goes out once
  per profile: a marker in `.build-device/notify-prep` keeps `RunAtLoad` from repeating it.
- **As the run starts.** `empiezo a re-firmar. Instalo en unos segundos: desbloquea el iPhone`.
  Not earlier: the install lasts four seconds and iOS locks the screen again long before a
  "five minutes before" alert would pay off, so the only useful moment is the one the install
  is about to use.
- **The outcome.** `Cambio re-firmada hasta …` on success, `No se pudo re-firmar: …` with the
  reason on failure — the one that matters, because a failed install is invisible on the phone
  until the app refuses to open. A failure no later run can fix says which one it is: when Xcode
  has lost the Apple ID account that issues the profile, the alert reads
  `Xcode has no Apple ID account: add it in Xcode > Settings > Accounts` instead of a generic
  build failure, because waiting is exactly what does not work there.

The install is the only step that needs a human, so it retries instead of giving up: six
attempts twenty seconds apart (`CAMBIO_INSTALL_ATTEMPTS`, `CAMBIO_INSTALL_SPACING`) give your
reaction time a couple of minutes to land in. A run that still cannot install leaves the state
untouched and is retried the next day.

ntfy carries them because it needs nothing from macOS: one HTTP POST, no AppleEvents, no
permission, and the message waits in the topic until the phone collects it — useful when the
Mac does its job while you are away. Setup, once:

1. Install **ntfy** (ntfy.sh) on the iPhone and subscribe to the topic you write in
   `~/Library/Application Support/Cambio/notify.conf` (`ntfy_topic=`).
2. Nothing else. The next due run publishes.

That file is deliberately outside both git *and* the build cache: `.build-device/` is derived
state and `rm -rf .build-device` is a normal repair step, which would silently take the topic
with it and leave a script that can no longer reach the phone. The old location
(`.build-device/notify.conf`) is still read as a fallback for installs that predate the move.
The topic is a capability — whoever knows it can read *and* publish — so it never reaches a
commit, and the log only gets a stub that never shows more than a third of it. A self-hosted
server goes in `ntfy_server=` next to it (a bare host is upgraded to `https://`, so a topic is
never posted in cleartext by accident); `CAMBIO_NTFY_TOPIC` and `CAMBIO_NTFY_SERVER` override
the file for a single run, and a value that is not a topic name is refused before anything
touches the network.

The same file can hold an iMessage destination (`imessage_to=+52…`), which is only used when no
topic is configured. It costs nothing while unset, but it is the fragile channel: a stuck
Messages instance answers AppleEvents with nothing at all, so a send there runs under a
watchdog (`CAMBIO_IMESSAGE_TIMEOUT`, 20s) and a hang is logged as
`phone alert FAILED … no answer from Messages`.

Notifications never change the outcome of a refresh: the log records whether the alert left,
and the run continues either way.

What it needs, and when it will not be enough:

- The Mac has to be awake and on the same network as the iPhone, or the phone has to be
  plugged in. The build needs nothing but the Mac; only the install talks to the phone, and
  it wants the phone unlocked — that is what the starting alert and the retries are for.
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

The refresh script has its own suite. It runs in a sandbox — stub `xcodebuild`,
`devicectl`, `security` and `osascript`, a throwaway profile folder and state — so it
never builds for real, never installs on the phone and never deletes a real profile:

```bash
tools/tests/refresh-signing.test.sh
```

## Behaviour carried over from the web app

- **Centavos everywhere.** Amounts are `Int` centavos; no float touches the arithmetic.
- **Typed amounts.** `parseAmount` accepts `1500`, `$1,500`, `1500.5`, `1,500.50`, `1.500`
  (1500), `1,50` (1.50), `0.05`, `0.` (0) and `12,5,` (1250), and rejects `abc`, `-100`,
  `1.2345`, `1,,500`, `12,3456`. `formatCents` prints `$1,500.50`, always two decimals,
  sign before the symbol.
- **Keypad only.** The two amount rows are read-only buttons: tapping one points the keypad
  at it, so the system keyboard never covers the screen. Four columns, laid out like a
  calculator: digits on the left, the two erasing keys (`⌫` and 🗑) in the right column, `00`
  under them so `15` becomes `1500` in one tap, and a `0` that takes half of the bottom row.
  Twelve digits, two fraction digits, and a backspace that repeats while held (~11 digits a
  second); no decimal separator key: a cashier types whole pesos, so cents only reach a field
  through `Exacto`, a round or the calculator. `⌫` drops those cents in one tap.
- **One key forward.** The green key next to `0` says what comes next. On the total it is
  `Recibido`, which closes any open sum and moves to the cash (a refused sum stays on the total
  and says why). On the cash it is `Nueva operación` once the payment covers the total, and
  until then it is off and says why: `Faltan $48`, `Falta el efectivo`. On a split bill it is
  `Cobrar persona N`, which moves to the next pending one.
- **Answering keys.** Every key, chip and action button shrinks slightly while pressed and
  the keypad gives a light tap, so a missed or doubled tap is felt instead of guessed. A
  charge answers with a success tap.
- **Breakdown.** Bills 1000/500/200/100/50/20 and coins 20/10/5/2/1/0.50/0.20/0.10/0.05,
  greedy and descending. The change is rounded *down* to the whole peso first — the cents left
  behind stay in the store — so no coin below a peso is ever handed back, and the panel says
  what it was rounded from and where the cents went. A short payment is the missing amount,
  never a negative change, and it is never rounded.
- **Split bill.** `Dividir cuenta` opens a sheet with a `−`/`+` stepper from 1 to 50 and what
  each person pays; no numeric field, so an invalid count is unreachable, and one person means
  the bill is not split. The leftover centavos go to the first people: the shares always add up
  to the total. A strip of people picks whose cash is being typed. `Cobrar` locks that person,
  marks them with a check and moves on; a charged person can still be selected to read their
  change or to `Deshacer` the charge, but no key edits the amount. Editing the total or the
  count invalidates every capture, because each share has changed. `Exacto` and the quick-cash
  rounds are computed from that person's share, never from the total.
- **Undoable clear.** `Nueva operación` clears at once, goes back to one person and floats a
  five second undo over the top of the screen; typing, changing the split or charging closes the window, because undoing
  then would throw the new sale away.
- **One screen.** Header, the two amounts, the people when split, the result block, the strip
  and the keypad. The result block takes the leftover height and draws the breakdown once:
  notes as rectangles, coins as circles, green when there is change to hand over, red when cash
  is missing. Amounts drop `.00` (`$368`, `$333.34`). Short phones get smaller keys and a
  smaller number; accessibility text sizes let the screen scroll instead of clipping.
- **One strip.** On the total it holds the operators; on the cash, `Exacto`, the two nearest
  rounds and the fixed bills, scrolling sideways; on a charged person, the way to undo it.
- **Fixed bills.** `+$50`, `+$100`, `+$200` and `+$500` add on top of what was already
  received, so a customer hand-counting bills never types. They stay off a split bill, where
  each person pays their own share.

### Deviations from the web app

- The status line does not show the connection indicator (`Sin conexión` / `Offline listo`):
  a native app never loses its own bundle, so the state would always read the same.
- On a split bill the received row shows the person the keypad is pointing at, or the
  first person still pending when the keypad points at the total. The web app always has a
  person selected in that mode.
- The change is rounded down to the whole peso instead of reporting centavos the cashier cannot
  hand out. The web app kept the exact fraction and warned that no such coin exists; rounding
  answers that question instead of leaving it open.

## Money handling

`Money.parseAmount` mirrors the web rules exactly, including the two ambiguous cases: a
lone separator followed by exactly three digits groups thousands (`1.500` is 1500 pesos)
and one followed by one or two digits is decimal (`1,50` is 1.50 pesos). With both
separators the rightmost one is the decimal mark.

## Licence

Private project.
