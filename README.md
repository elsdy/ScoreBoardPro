# ScoreBoard Pro

A universal sports scoreboard for iOS + watchOS. Sport presets define the
scoring rules declaratively (game points, deuce, sets, serve rotation, side
switches), multiple players join one match session from their own iPhone +
Apple Watch, the host iPhone mirrors a jumbotron view to an external display,
and presets/skins are sold via StoreKit 2 in-app purchases.

## Requirements

- Xcode 15.4+ (iOS 17 / watchOS 10 SDKs)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) — the `.xcodeproj` is
  generated from `project.yml` and never edited by hand

## Getting started

```bash
# 1. Clone and move INTO the repository — xcodegen looks for project.yml
#    in the current directory, so every command below must run from the
#    repository root.
git clone https://github.com/elsdy/ScoreBoardPro.git
cd ScoreBoardPro

# 2. Install XcodeGen (skip if already installed)
brew install xcodegen

# 3. Generate the Xcode project and open it
xcodegen generate
open ScoreBoardPro.xcodeproj
```

Run the `ScoreBoard` scheme. The scheme is pre-wired to
`ScoreBoard/ScoreBoard.storekit`, so purchases work in the simulator.

> **Troubleshooting**: an error like
> `No project spec found at /Users/<you>/project.yml` means `xcodegen` was
> run outside the repository. `cd` into the cloned `ScoreBoardPro` folder
> (the one containing `project.yml`) and run `xcodegen generate` again —
> or point it at the spec explicitly:
> `xcodegen generate --spec /path/to/ScoreBoardPro/project.yml`.
> The `.xcodeproj` is intentionally not committed; it is always generated
> from `project.yml`.

## Tests

The domain layer is a standalone Swift package with no UI dependencies:

```bash
cd ScoreCore && swift test        # pure SwiftPM, runs anywhere (incl. Linux)
```

or through Xcode:

```bash
xcodebuild test -scheme ScoreBoard -destination 'platform=iOS Simulator,name=iPhone 15'
```

## Architecture

| Target | Role |
| --- | --- |
| `ScoreCore` | Local Swift package: domain models, event-sourced score engine, presets/skins JSON, sync protocol. Zero UI-framework dependencies. |
| `ScoreBoard` | iOS app: SwiftUI + MVVM, MultipeerConnectivity sessions, WatchConnectivity bridge, external display scene, StoreKit 2. |
| `ScoreBoardWatch` | watchOS app: giant tap-to-score UI, talks only to its paired iPhone. |

### Score engine (event sourcing)

State is never mutated: `MatchEvent`s (`pointScored`, `undo`, `timeout`) are
appended to a log and `MatchState` is derived by replay
(`ScoreEngine.replay`). Undo removes the latest point at the log level, so it
is free — and multi-device merging is deterministic because the host orders
events.

### Session roles

- **Host** iPhone creates the match, assigns sequence numbers
  (source of truth), and can score for anyone (referee mode).
- **Participants** claim a player slot, get optimistic local updates, and are
  reconciled by host confirmations. On reconnect the host resends a full
  snapshot of the event log.
- **Watches** talk only to their own iPhone via WatchConnectivity
  (`sendMessage` fast path + `updateApplicationContext` recovery — and
  MultipeerConnectivity does not exist on watchOS). The phone relays into the
  multipeer session.

### Data-driven content

Sport presets (`ScoreCore/Sources/ScoreCore/Resources/preset_*.json`) and
skins (`skin_*.json`) are bundled JSON decoded into `SportPreset` /
`SkinDefinition`. New sports and skins ship without code changes.

## Store products

| Product ID | Content |
| --- | --- |
| `preset.table_tennis` … `preset.squash` | Individual sport presets |
| `preset.all` | All-sports bundle |
| `skin.stadium_night`, `skin.retro_led` | Paid skins (Classic Dark is free) |

One sport is free: the user picks it during onboarding.
