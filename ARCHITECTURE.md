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
| **Persistence** | Local metadata + drawing blobs, autosave, integrity | Remote conflict policy details |
| **Sync** | Pending ops, upload/download, status | Rendering strokes |
| **Backend** | Auth, permissions, collaboration rooms, S3 metadata | PencilKit types |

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
- Sync work will use structured concurrency and an operation queue (Day 9).

## Offline First

Local writes succeed without the network. Sync queues pending operations and reconciles when connectivity returns. Drawing never waits on the server.

## Collaboration (Day 10–11)

Operation-based sync with versioned ops, room authorization, and presence. Yjs is **not** assumed for Swift until native compatibility is verified; the document op contract stays platform-independent.
