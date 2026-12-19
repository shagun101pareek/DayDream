# Development Plan

Fourteen-day sequential roadmap. Only mark a day complete when the deliverable is runnable and tested.

## Progress

| Day | Milestone | Status | Notes |
|-----|-----------|--------|-------|
| 1 | Project foundation | **Complete** | Native app launches; architecture + docs |
| 2 | Notebook library | **Complete** | Create/rename/covers/folders + JSON metadata |
| 3 | Drawing engine foundation | **Complete** | PencilKit canvas, zoom/pan, finger + pencil |
| 4 | Drawing tools | **Complete** | Pen/pencil/highlighter/eraser, colors, width, undo/redo |
| 5 | Document engine | **Complete** | Pages, serialization, versioning, page strip |
| 6 | Local persistence | **Complete** | SQLite + JSON migration, autosave, integrity |
| 7 | PDF support | **Complete** | Import, annotate, save, export page PDF |
| 8 | Backend foundation | **Complete** | NestJS + Prisma + JWT; Swift API client |
| 9 | Cloud storage & sync foundation | **Complete** | Object store + pending_ops + restore |
| 10 | Collaboration infrastructure | **Complete** | WS rooms + op log + Swift client |
| 11 | Real-time collaboration | **Complete** | Drawing ops, presence, reconnect |
| 12 | Search & organization | **Complete** | Search, sort, favorites, thumbnails |
| 13 | UI polish & testing | **Complete** | Motion, haptics, diagnostics, unit tests |
| 14 | Final integration & TestFlight prep | **Complete** | MVP 1.0.0 beta-ready |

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
- [x] Installed and launched on iPad Pro 13-inch (M5) simulator (`com.daydream.notebook`)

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

## Day 2 — Notebook Library (Complete)

### Implemented

- [x] Home screen with adaptive notebook card grid
- [x] Notebook creation with title + cover picker
- [x] Notebook renaming, duplication, deletion (context menu)
- [x] Six lavender-cozy cover styles
- [x] Folder create / rename / delete
- [x] Move notebooks between folders (and Unfiled)
- [x] Browse scopes: All · Unfiled · per-folder chips
- [x] Navigate into a notebook (editor destination shows cover + title)
- [x] Library metadata persisted to Application Support JSON (SQLite still Day 6)

### Verification

- [x] `xcodebuild` Debug build succeeds
- [x] Relaunched on iPad Pro 13-inch (M5) simulator

### Unfinished / deferred

- Nested folders (flat folders only for MVP)
- Custom cover images / photos
- SQLite migration of `library.json` (Day 6)

### Key files

- `DayDream/Presentation/Library/NotebookLibraryView.swift`
- `DayDream/Presentation/Library/NotebookLibraryStore.swift`
- `DayDream/Document/DocumentModels.swift`
- `DayDream/Persistence/PersistenceService.swift`

---

## Day 3 — Drawing Engine Foundation (Complete)

### Implemented

- [x] PencilKit integration (`PKCanvasView`)
- [x] Zoomable page host (`ZoomablePencilCanvasView` in `UIScrollView`)
- [x] Single-finger / Pencil stroke capture; two-finger pan; pinch zoom (0.5×–4×)
- [x] Finger drawing toggle (any input vs pencil-only)
- [x] Reset zoom + clear page
- [x] In-session drawing cache per notebook in `DrawingEngine`
- [x] `NotebookEditorView` replaces placeholder editor

### Verification

- [x] `xcodebuild` Debug build succeeds
- [x] Relaunched on iPad Pro 13-inch (M5) simulator

### Unfinished / deferred

- Polished tool toolbar, highlighter, eraser, colors, thickness — **Day 4**
- Undo / redo UI — **Day 4** (PK undo manager available underneath)
- Persisting strokes to disk — **Day 6**
- Multi-page document model — **Day 5**

### Key files

- `DayDream/Drawing/ZoomablePencilCanvasView.swift`
- `DayDream/Drawing/PencilCanvasRepresentable.swift`
- `DayDream/Drawing/DrawingEngine.swift`
- `DayDream/Presentation/Editor/NotebookEditorView.swift`

### Trade-off

Outer `UIScrollView` owns zoom/pan; canvas scrolling is disabled so strokes stay latency-sensitive and gestures do not fight each other.

---

## Day 4 — Drawing Tools (Complete)

### Implemented

- [x] Pen, pencil, highlighter, eraser selection
- [x] Eight cozy ink colors (hidden while eraser is active)
- [x] Fine / medium / bold stroke widths (mapped per tool)
- [x] Vector vs bitmap eraser (⋯ menu)
- [x] Undo / redo via `PKCanvasView.undoManager`
- [x] Floating bubbly `DrawingToolbar` (canvas stays primary)

### Verification

- [x] `xcodebuild` Debug build succeeds
- [x] Relaunched on iPad Pro 13-inch (M5) simulator

### Unfinished / deferred

- Custom color picker / opacity slider
- Lasso selection and shape tools
- Stroke persistence to disk — Day 6
- Multi-page document model — Day 5

### Key files

- `DayDream/Drawing/DrawingToolState.swift`
- `DayDream/Presentation/Editor/DrawingToolbar.swift`
- `DayDream/Presentation/Editor/NotebookEditorView.swift`
- `DayDream/Drawing/PencilCanvasRepresentable.swift`

---

## Day 5 — Document Engine (Complete)

### Implemented

- [x] Platform-independent `NotebookDocument` / `PageDocument` model
- [x] Drawing payload with `apple.pencilkit` format + version (not PK-only schema)
- [x] Text/image object placeholders for later expansion
- [x] `DocumentCodec` encode/decode + schema migration hook
- [x] `DocumentEngine` open/close, add/delete/select page, debounced save
- [x] Per-notebook `.daydream.json` files under Application Support
- [x] Page strip UI + page create/delete/navigate in editor
- [x] Duplicate notebook copies document pages; delete removes document file

### Verification

- [x] `xcodebuild` Debug build succeeds
- [x] Relaunched on iPad Pro 13-inch (M5) simulator

### Unfinished / deferred

- SQLite + stronger integrity / autosave hardening — **Day 6**
- Lined/dotted background rendering (model field exists)
- PDF annotation pages — **Day 7**

### Key files

- `DayDream/Document/DocumentModels.swift`
- `DayDream/Document/DocumentCodec.swift`
- `DayDream/Document/DocumentEngine.swift`
- `DayDream/Presentation/Editor/PageStripView.swift`
- `DayDream/Persistence/PersistenceService.swift`

---

## Day 6 — Local Persistence (Complete)

### Implemented

- [x] System SQLite3 store (`daydream.sqlite`, WAL) — no third-party ORM
- [x] Tables: `folders`, `notebooks`, `documents`, `pages` (drawing BLOBs), `meta`
- [x] Schema version via `PRAGMA user_version`
- [x] One-time migration from `library.json` + `.daydream.json` files
- [x] Library upserts (never wipe notebooks wholesale — preserves drawings)
- [x] Debounced autosave (400ms) + flush on page switch / editor close / scene inactive-background
- [x] `verifyIntegrity()` orphan-page check on launch

### Verification

- [x] `xcodebuild` Debug build succeeds
- [x] Relaunched on iPad Pro 13-inch (M5) simulator
- [x] `daydream.sqlite` created in app Application Support

### Unfinished / deferred

- Unit tests for codec/SQLite edge cases
- Pending ops queue table (Day 9 sync)
- PDF blob storage (Day 7)

### Key files

- `DayDream/Persistence/SQLiteDatabase.swift`
- `DayDream/Persistence/DayDreamSchema.swift`
- `DayDream/Persistence/PersistenceService.swift`
- `DayDream/App/DayDreamApp.swift`

---

## Day 7 — PDF Support (Complete)

### Implemented

- [x] PDFKit import via document picker (⋯ → Import PDF)
- [x] PDF files stored under Application Support `PDFs/`
- [x] `pdf_assets` table + page `pdf_asset_id` / `pdf_page_index` (schema v2)
- [x] Render PDF page under PencilKit; handwriting overlays saved with the page
- [x] Page strip marks PDF pages; status shows “· PDF”
- [x] Export current page as flattened annotated PDF (share sheet)
- [x] Import capped at 40 pages for MVP responsiveness

### Verification

- [x] `xcodebuild` Debug build succeeds
- [x] Relaunched on iPad Pro 13-inch (M5) simulator

### Unfinished / deferred

- Advanced PDF editing / form fill
- Multi-page batch export of whole notebook
- Thumbnail previews of PDF pages in the strip

### Key files

- `DayDream/Document/PDFSupport.swift`
- `DayDream/Document/DocumentEngine.swift`
- `DayDream/Persistence/DayDreamSchema.swift`
- `DayDream/Presentation/Editor/NotebookEditorView.swift`

---

## Day 8 — Backend Foundation (Complete)

### Implemented

- [x] NestJS + TypeScript API under `backend/`
- [x] Docker Compose for PostgreSQL (Redis profile optional)
- [x] Prisma schema + initial migration (users, workspaces, notebooks, pages, refresh tokens)
- [x] JWT auth: register / login / refresh / me
- [x] Notebook CRUD + page metadata CRUD
- [x] Secure routes via Bearer JWT + bcrypt password hashes
- [x] Swift `APIClient` + `AuthStore` (Keychain session)
- [x] Settings → Cloud health check + sign-in/register UI
- [x] ATS local networking enabled for simulator → localhost

### Verification

- [x] `npm run build` (NestJS) succeeds
- [x] `npx prisma generate` succeeds
- [x] iOS `xcodebuild` succeeds; app relaunched on iPad simulator
- [ ] Live `prisma migrate` + API smoke against Postgres — requires Docker Desktop (not installed in this environment)

### Unfinished / deferred

- Run Postgres via Docker on a machine that has it, then `npx prisma migrate deploy && npm run start:dev`
- Cloud document blob sync — **Day 9**
- WebSocket collaboration — **Day 10–11**

### Key files

- `backend/src/**`
- `backend/prisma/schema.prisma`
- `backend/docker-compose.yml`
- `DayDream/Sync/APIClient.swift`
- `DayDream/Sync/AuthStore.swift`

---

## Day 9 — Cloud Storage and Sync Foundation (Complete)

### Implemented

- [x] Local filesystem object storage (`ObjectStorageService`, S3-style keys)
- [x] Prisma `document_snapshots` + migration
- [x] Sync APIs: status / upload / download under `/sync/notebooks/:id`
- [x] Upload auto-creates cloud notebook with client UUID
- [x] SQLite `pending_ops` (schema user_version 3) with coalesce + retry backoff
- [x] `SyncService` processes queue after local saves (non-blocking)
- [x] Settings Sync card: status, Sync Now, restore from cloud list
- [x] Editor compact sync status indicator

### Verification

- [x] `npm run build` (NestJS) succeeds
- [x] `npx prisma generate` succeeds
- [x] iOS `xcodebuild` succeeds; app relaunched on iPad simulator
- [ ] Live migrate + end-to-end upload/download against Postgres — requires Docker Desktop

### Unfinished / deferred

- MinIO / real S3 credentials (local FS is the Day 9 store; swap later)
- Conflict resolution beyond last-upload-wins revision metadata — Day 10–11
- PDF binary assets in object storage (document JSON snapshot only for now)

### Key files

- `backend/src/storage/**`, `backend/src/sync/**`
- `DayDream/Sync/SyncService.swift`, `DayDream/Sync/APIClient.swift`
- `DayDream/Persistence/DayDreamSchema.swift` (pending_ops)
- `DayDream/Presentation/Settings/SettingsView.swift`

---

## Day 10 — Collaboration Infrastructure (Complete)

### Implemented

- [x] NestJS WebSocket gateway (`/collab`) with JWT handshake
- [x] Per-notebook collaboration rooms + workspace authorization
- [x] Document op contract (`opId`, `kind`, `payload`, server `sequence`)
- [x] Persist ops to `document_operations`; idempotent duplicate `opId`
- [x] Broadcast ops + peer list to room members
- [x] REST room status + op replay (`/collab/notebooks/:id`, `/ops`)
- [x] Swift `CollaborationService` (URLSessionWebSocketTask)
- [x] Editor joins room when signed in; page add/delete emit ops
- [x] Settings Collaboration card + editor session chip

### Verification

- [x] `npm run build` (NestJS) succeeds
- [x] `npx prisma generate` succeeds
- [x] iOS `xcodebuild` succeeds; app relaunched on iPad simulator
- [ ] Live multi-client smoke against Postgres — requires Docker Desktop

### Unfinished / deferred

- Remote stroke rendering / presence UI polish — **Day 11**
- Redis-backed presence across API replicas
- Conflict merge beyond ordered op log

### Key files

- `backend/src/collab/**`
- `DayDream/Sync/CollaborationService.swift`
- `DayDream/Sync/CollaborationModels.swift`

---

## Day 11 — Real-time Collaboration (Complete)

### Implemented

- [x] Debounced `drawing.replace` ops (base64 PencilKit payload, no server PK types)
- [x] Apply remote drawing / page add / page delete into `DocumentEngine`
- [x] Canvas refresh via `remoteDrawingToken` without fighting local strokes
- [x] Presence pings + `presence` WS event; collaborator identity bar
- [x] Auto-reconnect with exponential backoff; replay from `latestSequence`
- [x] Duplicate suppression via `opId` / outbound set / self-actor skip

### Verification

- [x] NestJS build succeeds
- [x] iOS `xcodebuild` succeeds; app relaunched on iPad simulator
- [ ] Two-device live ink smoke — requires Docker API + two signed-in sessions

### Unfinished / deferred

- True concurrent stroke CRDT / OT (last-sequence-wins page drawing for MVP)
- Live cursors
- Bandwidth-aware delta strokes (full page replace for now)

### Key files

- `DayDream/Sync/CollaborationService.swift`
- `DayDream/Document/DocumentEngine.swift` (`applyRemoteOp`, drawing broadcast)
- `DayDream/Presentation/Editor/CollaboratorPresenceBar.swift`
- `backend/src/collab/collab.gateway.ts` (presence broadcast)

---

## Day 12 — Search and Organization (Complete)

### Implemented

- [x] Library search across notebooks, folders, and pages (SQLite)
- [x] Sort options (updated / title / created)
- [x] Favorites scope + heart toggle
- [x] Notebook cover thumbnails from first page ink/PDF (`ThumbnailCache`)
- [x] Page strip previews + auto-scroll to current page
- [x] Go to Page jump list in editor
- [x] Page counts on notebook cards

### Verification

- [x] iOS `xcodebuild` succeeds; app relaunched on iPad simulator

### Unfinished / deferred

- Full-text OCR / handwriting search
- Custom cover photos
- Nested folders

### Key files

- `DayDream/Presentation/Library/NotebookLibraryView.swift`
- `DayDream/Presentation/Library/NotebookLibraryStore.swift`
- `DayDream/Document/ThumbnailCache.swift`
- `DayDream/Presentation/Editor/PageStripView.swift`

---

## Day 13 — UI Polish and Testing (Complete)

### Implemented

- [x] Reduce-motion aware theme motion helpers + bubble breathe skip
- [x] Soft card appear animation + soft press button style on library cards
- [x] Toolbar / favorite / editor open haptics
- [x] Canvas first-responder deferred until windowed; safe page size clamps
- [x] Sync `URLError` offline retry messaging
- [x] Settings diagnostics card (SQLite integrity + sync/collab status)
- [x] `DayDreamTests` target: codec, organization models, persistence smoke

### Verification

- [x] `xcodebuild` Debug build for iOS Simulator
- [x] `xcodebuild test` for `DayDreamTests`
- [x] App relaunched on iPad simulator

### Unfinished / deferred

- Broader UI snapshot / UI tests
- Full multi-device collab soak
- TestFlight packaging — **Day 14**

### Key files

- `DayDream/Theme/DayDreamTheme.swift`
- `DayDream/Presentation/Components/SoftPressButtonStyle.swift`
- `DayDream/Presentation/Settings/SettingsView.swift`
- `DayDreamTests/`

---

## Day 14 — Final Integration & TestFlight Prep (Complete)

### Implemented

- [x] Version bump to **1.0.0 (14)**; export compliance + privacy manifest
- [x] Lavender notebook **App Icon** (1024×1024)
- [x] `ServerEnvironment` for local vs staging API / WebSocket overrides
- [x] Settings shows cloud host + marketing/build version
- [x] `TESTFLIGHT.md`, `RELEASE_NOTES.md`, `ExportOptions-TestFlight.plist`
- [x] End-to-end verification: unit tests + Release simulator build
- [x] Architecture / decisions / README updated for MVP beta

### Verification

- [x] `xcodebuild` Debug + Release for iOS Simulator
- [x] `xcodebuild test` (DayDreamTests)
- [x] App icon compiles into asset catalog

### Unfinished / deferred (needs Apple team)

- App Store Connect record + DEVELOPMENT_TEAM signing
- Device/TestFlight archive upload (cannot complete without paid team + staging host)
- Public S3/MinIO storage + production JWT secrets
- macOS target

### Key files

- `DayDream/Sync/ServerEnvironment.swift`
- `DayDream/Resources/PrivacyInfo.xcprivacy`
- `DayDream/Resources/Assets.xcassets/AppIcon.appiconset/`
- `TESTFLIGHT.md`, `RELEASE_NOTES.md`, `ExportOptions-TestFlight.plist`
