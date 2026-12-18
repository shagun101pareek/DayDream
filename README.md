# DayDream

A native Apple digital notebook for handwriting, organization, and collaboration — with a lavender, bubbly, cozy feel. Primary platform: **iPad + Apple Pencil**.

## Status

**Day 1 complete** — project foundation, modular architecture, navigation shell, reusable components, and documentation. The app launches on iPhone and iPad simulators.

| Milestone | Focus | Status |
|-----------|--------|--------|
| Day 1 | Project foundation | Done |
| Day 2 | Notebook library | Next |
| Day 3–4 | Drawing engine & tools | Planned |
| Day 5–6 | Document model & local persistence | Planned |
| Day 7 | PDF annotation | Planned |
| Day 8–9 | Backend & cloud sync foundation | Planned |
| Day 10–11 | Collaboration | Planned |
| Day 12–14 | Polish, testing, TestFlight prep | Planned |

## Requirements

- macOS with Xcode 16+ (tested with Xcode 27 / Swift 6)
- iOS 17.0+ deployment target
- iPad simulator or device recommended

## Open & Run

```bash
open DayDream.xcodeproj
```

In Xcode:

1. Select the **DayDream** scheme.
2. Choose an **iPad** simulator (e.g. iPad Pro).
3. Press **Run** (⌘R).

Or from the CLI:

```bash
xcodebuild -scheme DayDream -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M4)' -configuration Debug build
```

## Project Layout

```
DayDream/
├── App/                 # Entry point & dependency container
├── Presentation/        # SwiftUI screens, navigation, components
├── Theme/               # Lavender cozy design tokens
├── Drawing/             # PencilKit engine (contract Day 1; impl Day 3+)
├── Document/            # Platform-independent document model
├── Persistence/         # Local save/load boundary
├── Sync/                # Cloud sync boundary
└── Resources/           # Assets
```

## Documentation

- [ARCHITECTURE.md](ARCHITECTURE.md) — modules and boundaries
- [DEVELOPMENT_PLAN.md](DEVELOPMENT_PLAN.md) — 14-day plan and progress
- [DECISIONS.md](DECISIONS.md) — architecture decision records
- [DATABASE.md](DATABASE.md) — data stores (local + server)
- [API.md](API.md) — backend API surface (Day 8+)

## Design

Visual direction: soft lavender washes, rounded typography (SF Rounded), bubbly surfaces, calm motion. Light and dark modes are supported from Day 1.

## Engineering Rules

Build working features one day at a time. Never block drawing on network I/O. Keep modules independent. Do not claim sync, offline, or collaboration works until tested.
