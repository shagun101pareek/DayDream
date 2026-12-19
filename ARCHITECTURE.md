# Architecture

DayDream is a native SwiftUI application with clear module boundaries. The drawing experience must remain responsive; network and sync work never block the canvas.

## Layers

```
┌─────────────────────────────────────────┐
│ Presentation                            │
│  Navigation · Library · Editor · UI     │
├─────────────────────────────────────────┤
│ Drawing Engine                          │
│  PencilKit · tools · zoom/pan · undo    │
├─────────────────────────────────────────┤
│ Document Engine                         │
│  Notebooks · pages · objects · serialize│
├─────────────────────────────────────────┤
│ Persistence          │ Synchronization │
│  SQLite / files      │  Ops queue · cloud│
├──────────────────────┴──────────────────┤
│ Backend (NestJS) — Day 8+               │
│  Auth · APIs · WS · object storage      │
└─────────────────────────────────────────┘
```

## Module Responsibilities

| Module | Owns | Must not own |
|--------|------|----------------|
| **Presentation** | Navigation, library UI, toolbars, settings | Stroke storage format, sync protocol |
| **Drawing** | PencilKit canvas, tools, gestures, undo/redo | Cloud upload, notebook metadata CRUD |
| **Document** | Platform-independent model, serialization, versioning | UI layout, network transport |
| **Persistence** | Local metadata + drawing blobs, autosave, integrity, pending_ops | Remote conflict policy details |
| **Sync** | Pending ops, upload/download, status | Rendering strokes |
| **Backend** | Auth, permissions, collaboration rooms, object storage metadata | PencilKit types |

### Drawing host (Day 3)

- `ZoomablePencilCanvasView` embeds `PKCanvasView` inside a `UIScrollView`.
- Canvas `isScrollEnabled = false` so one finger / Pencil draws; pinch and two-finger pan go to the scroll view.
- Presentation talks to Drawing through `PencilCanvasRepresentable`; page ink is owned by `DocumentEngine`.

### Document engine (Day 5)

- `NotebookDocument` → ordered `PageDocument`s with background, drawing payload, text/image placeholders.
- `DocumentCodec` encodes/decodes the logical document and validates drawing payloads.
- `DocumentEngine` opens a notebook, switches pages, creates/deletes pages, debounces autosave.

### Persistence (Day 6)

- `LocalPersistenceService` stores library + documents in `daydream.sqlite` (WAL, foreign keys).
- Page ink lives in `pages.drawing_blob` with format metadata columns.
- Autosave flushes on debounce, page switch, editor close, and scene inactive/background.
- One-time import from Day 5 JSON files; `verifyIntegrity()` runs at launch.

### PDF annotation (Day 7)

- Import copies the PDF into `PDFs/` and creates one notebook page per PDF page (cap 40).
- `ZoomablePencilCanvasView` draws the PDF page image under a transparent `PKCanvasView`.
- Export composites the PDF page + current ink into a shareable flat PDF.

### Backend (Day 8)

- NestJS service in `backend/` with Prisma → PostgreSQL.
- Auth issues JWT access + refresh tokens; notebooks/pages are workspace-scoped metadata APIs.
- iOS `APIClient` / `AuthStore` talk to `http://127.0.0.1:3000/api/v1` from Settings (drawing stays offline-first).

### Cloud sync (Day 9)

- Local `pending_ops` queue in SQLite; `SyncService` uploads `DocumentCodec` JSON after saves.
- Server stores blobs via `ObjectStorageService` (filesystem keys) and metadata in `document_snapshots`.
- Upload creates the cloud notebook with the **same UUID** as the local notebook when missing.
- Restore downloads a snapshot into SQLite + library; editor shows compact sync status.

### Collaboration (Day 10–11)

- Native WebSocket gateway at `/collab` (JWT via query token).
- Per-notebook rooms with membership checks; in-memory peer list.
- Append-only `document_operations` with client `opId` + server `sequence`.
- Debounced `drawing.replace` ops carry base64 PencilKit bytes; DocumentEngine applies remotes.
- Presence pings broadcast as ephemeral `presence` events; editor shows collaborator chips.
- Auto-reconnect replays from last sequence; duplicates suppressed client-side.

### Library organization (Day 12)

- Search notebooks/folders/pages via SQLite; sort + favorites in the library store.
- `ThumbnailCache` renders low-res page previews for cards and the page strip.
- Editor page strip auto-scrolls; Go to Page jump list for longer notebooks.

### Polish & testing (Day 13)

- Theme motion prefers system Reduce Motion; soft press + card settle animations.
- Light haptics on tool changes, favorites, and editor open.
- Settings diagnostics runs SQLite integrity and surfaces sync/collab counters.
- `DayDreamTests` covers `DocumentCodec`, wire-stable enums, and temp-store smoke.

### Release readiness (Day 14)

- `ServerEnvironment` selects local (`127.0.0.1`) or Info.plist / env staging hosts for REST + collab WS.
- App icon, privacy manifest, export-compliance flag, marketing version `1.0.0` / build `14`.
- TestFlight packaging docs and export options; archive upload still requires an Apple team.

## Dependency Flow

- `AppEnvironment` is the composition root. Views receive services through SwiftUI `Environment`.
- Presentation depends on Document / Persistence / Sync / Drawing **protocols**, not concrete backends.
- Document models must remain understandable without PencilKit. Drawing data is stored as an explicit serialized payload with a version field (strategy finalized Day 5–6).
- Sync consumes document operations; it does not mutate the canvas directly. The editor applies remote ops through Document → Drawing.

## Navigation (Day 1)

- `RootView` — tab shell (Library, Settings)
- `AppRouter` — typed `NavigationStack` path (`library`, `notebook(id:)`, `settings`)
- Library is the home experience; editor destination is wired for Day 3 canvas.

## Platform Strategy

- **Shared** SwiftUI codebase; `TARGETED_DEVICE_FAMILY = 1,2` (iPhone + iPad).
- **iPad** is primary for handwriting.
- **iPhone** uses adaptive layouts (compact library / editor chrome).
- **macOS** deferred until the iPad document and persistence stack is stable (Catalyst or multiplatform target — decision TBD in DECISIONS.md).

## Concurrency

- Swift 6 with strict concurrency.
- UI and drawing coordination on `@MainActor`.
- Persistence uses an `actor` boundary for local store access.
- Sync uses structured concurrency and a SQLite pending-ops queue (Day 9); canvas never awaits network.

## Offline First

Local writes succeed without the network. Sync queues pending operations and reconciles when connectivity returns. Drawing never waits on the server.

## Collaboration (Day 10–11)

Rooms, authorization, ordered op log, drawing replace sync, presence, and reconnect are in place. Page drawings use last-sequence-wins for MVP (not a full CRDT). Yjs is **not** assumed for Swift; payloads stay platform-independent.
