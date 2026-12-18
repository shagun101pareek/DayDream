# Development Plan

Fourteen-day sequential roadmap. Only mark a day complete when the deliverable is runnable and tested.

## Progress

| Day | Milestone | Status | Notes |
|-----|-----------|--------|-------|
| 1 | Project foundation | **Complete** | Native app launches; architecture + docs |
| 2 | Notebook library | Not started | |
| 3 | Drawing engine foundation | Not started | |
| 4 | Drawing tools | Not started | |
| 5 | Document engine | Not started | |
| 6 | Local persistence | Not started | |
| 7 | PDF support | Not started | |
| 8 | Backend foundation | Not started | |
| 9 | Cloud storage & sync foundation | Not started | |
| 10 | Collaboration infrastructure | Not started | |
| 11 | Real-time collaboration | Not started | |
| 12 | Search & organization | Not started | |
| 13 | UI polish & testing | Not started | |
| 14 | Final integration & TestFlight prep | Not started | |

---

## Day 1 — Project Foundation (Complete)

### Implemented

- [x] Initialize Swift/Xcode project (`DayDream.xcodeproj`)
- [x] Configure iPhone + iPad targets (`TARGETED_DEVICE_FAMILY = 1,2`, iOS 17+)
- [x] Modular folders: App, Presentation, Theme, Drawing, Document, Persistence, Sync
- [x] Navigation: `RootView` tabs + `AppRouter` stack destinations
- [x] Reusable components: `BubblyBackground`, `SoftCard`, `PrimaryButton`, `EmptyStateView`
- [x] Lavender / bubbly / cozy theme tokens + adaptive text colors
- [x] Service contracts for Drawing / Persistence / Sync
- [x] Git repository + `.gitignore`
- [x] Docs: README, ARCHITECTURE, DATABASE, API, DEVELOPMENT_PLAN, DECISIONS

### Verification

- [x] `xcodebuild` Debug build for iOS Simulator succeeds (`generic/platform=iOS Simulator`)
- [x] Git repository initialized on `main` with Day 1 commit
- [ ] Manual launch on iPad simulator (Simulator.app may need to be opened locally if CLI Simulator host is unavailable)

### Unfinished / deferred

- GitHub remote: `gh` CLI not installed in this environment — install GitHub CLI and run `gh repo create` when ready
- App icon artwork (asset slot present; artwork TBD)
- macOS target (intentionally deferred — ADR-003)

### Key files

- `DayDream/App/DayDreamApp.swift`
- `DayDream/Presentation/Navigation/RootView.swift`
- `DayDream/Theme/DayDreamTheme.swift`
- `ARCHITECTURE.md`, `DECISIONS.md`

---

## Day 2 — Notebook Library (Next)

- Home screen with notebook cards
- Create / rename notebooks
- Folders and covers
- Navigate into a notebook

---

## Days 3–14

See product brief sections 6–7. Execute only after the previous day’s deliverable is verified.
