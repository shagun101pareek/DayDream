# DayDream

A native Apple digital notebook for handwriting, organization, and collaboration — with a lavender, bubbly, cozy feel. Primary platform: **iPad + Apple Pencil**.

## Status

**Day 14 complete — MVP 1.0.0** ready for internal beta once you set a Developer Team and staging API.

| Milestone | Focus | Status |
|-----------|--------|--------|
| Day 1 | Project foundation | Done |
| Day 2 | Notebook library | Done |
| Day 3 | Drawing engine foundation | Done |
| Day 4 | Drawing tools | Done |
| Day 5 | Document engine | Done |
| Day 6 | Local persistence | Done |
| Day 7 | PDF support | Done |
| Day 8 | Backend foundation | Done |
| Day 9 | Cloud sync foundation | Done |
| Day 10 | Collaboration infrastructure | Done |
| Day 11 | Real-time collaboration | Done |
| Day 12 | Search & organization | Done |
| Day 13 | UI polish & testing | Done |
| Day 14 | Final integration & TestFlight | Done |

### Backend (local)

```bash
cd backend
docker compose up -d postgres
cp .env.example .env   # if needed
npm install
npx prisma migrate deploy
npm run start:dev
```

Then in the app: **Settings → Cloud** → Check / Register → edit a notebook → **Settings → Sync**.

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
├── Drawing/             # PencilKit engine
├── Document/            # Platform-independent document model
├── Persistence/         # Local save/load boundary
├── Sync/                # Cloud sync + collab clients
└── Resources/           # Assets
DayDreamTests/           # Codec, persistence, and model unit tests
```

```bash
xcodebuild -scheme DayDream -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M4)' test
```

## TestFlight

See [TESTFLIGHT.md](TESTFLIGHT.md) and [RELEASE_NOTES.md](RELEASE_NOTES.md). Set `DEVELOPMENT_TEAM`, point Info.plist at a staging API, then Archive → App Store Connect.

## Documentation

- [ARCHITECTURE.md](ARCHITECTURE.md) — modules and boundaries
- [DEVELOPMENT_PLAN.md](DEVELOPMENT_PLAN.md) — 14-day plan and progress
- [DECISIONS.md](DECISIONS.md) — architecture decision records
- [DATABASE.md](DATABASE.md) — data stores (local + server)
- [API.md](API.md) — backend API surface (Day 8+)
- [TESTFLIGHT.md](TESTFLIGHT.md) — beta packaging checklist

## Design

Visual direction: soft lavender washes, rounded typography (SF Rounded), bubbly surfaces, calm motion. Light and dark modes are supported from Day 1.

## Engineering Rules

Build working features one day at a time. Never block drawing on network I/O. Keep modules independent. Do not claim sync, offline, or collaboration works until tested.
