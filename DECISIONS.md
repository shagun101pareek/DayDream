# Architecture Decisions

## ADR-001 — Native SwiftUI app (not WebView)

**Status:** Accepted (Day 1)

**Decision:** Ship a real native Apple app using Swift 6 + SwiftUI + PencilKit.

**Why:** Handwriting latency, Apple Pencil pressure, and PDF annotation require native frameworks. A wrapped web app cannot meet the product bar.

## ADR-002 — Modular folder architecture with protocol boundaries

**Status:** Accepted (Day 1)

**Decision:** Organize code into Presentation, Drawing, Document, Persistence, and Sync modules with protocol-facing services composed in `AppEnvironment`.

**Why:** Keeps Day 3–11 work isolated, testable, and replaceable (e.g. swap in-memory persistence for SQLite without rewriting UI).

## ADR-003 — Single iOS/iPadOS target for MVP

**Status:** Accepted (Day 1)

**Decision:** One application target with `TARGETED_DEVICE_FAMILY = 1,2`, deployment target iOS 17. Defer a dedicated macOS target until after local drawing + persistence are reliable.

**Trade-off:** Faster Day 1–7 focus on PencilKit. Mac UX comes later via shared SwiftUI + platform checks, not a parallel rewrite.

## ADR-004 — PencilKit is not the cloud document format

**Status:** Accepted (Day 1, implement Day 5–6)

**Decision:** Persist an explicit document model. PencilKit drawings are a rendering/input layer; serialized drawing payloads include format version for migration.

**Why:** Backend, collaboration, and future non-Apple clients cannot depend on opaque PKDrawing alone as the sole schema.

## ADR-005 — Operation-based sync; no Yjs forced into Swift

**Status:** Accepted (Day 1, implement Day 9–11)

**Decision:** Define a platform-independent operation log. Evaluate CRDT libraries only after verifying native Swift compatibility.

**Why:** Spec requirement; avoids premature dependency risk in the hot path of drawing sync.

## ADR-006 — Lavender, bubbly, cozy visual system

**Status:** Accepted (Day 1)

**Decision:** Soft lavender washes, SF Rounded typography, continuous corner radii (~22pt bubbles), gentle spring motion, light + dark adaptive ink.

**Why:** Product theme requirement. Brand must read clearly on the first viewport (wordmark + one supporting line + CTA), not only in nav chrome.

## ADR-007 — Backend stack reserved for Day 8+

**Status:** Accepted (Day 1)

**Decision:** NestJS + PostgreSQL + Prisma + Redis + S3-compatible storage as specified. No backend code in Day 1–7 beyond documented contracts in API.md / DATABASE.md.

**Why:** Local drawing and persistence must work offline first; premature backend work risks fake sync claims.

## ADR-008 — JSON library metadata until SQLite (Day 6)

**Status:** Accepted (Day 2)

**Decision:** Persist notebook/folder summaries to `library.json` in Application Support via `LocalPersistenceService`. Migrate to SQLite (and drawing blobs) on Day 6 without changing Presentation APIs (`NotebookLibraryStore` + `PersistenceServing`).

**Why:** Day 2 needs durable create/rename/folder flows before the document engine exists. JSON is enough for metadata volume; avoiding SQLite early keeps Day 2 focused on the library UX.

## ADR-009 — Scroll-view zoom host around PKCanvasView

**Status:** Accepted (Day 3)

**Decision:** Drive zoom/pan with an outer `UIScrollView` and keep `PKCanvasView.isScrollEnabled = false`, rather than relying on PKCanvasView’s own scrolling.

**Why:** Separates stroke capture from navigation gestures, matching Goodnotes-like feel and avoiding one-finger pan stealing ink input.

## ADR-010 — Custom floating toolbar over PKToolPicker

**Status:** Accepted (Day 4)

**Decision:** Ship a custom `DrawingToolbar` + `DrawingToolState` that builds `PKInkingTool` / `PKEraserTool`, instead of presenting Apple’s `PKToolPicker`.

**Why:** Matches the lavender/bubbly brand, keeps the canvas visually primary, and gives us explicit control over tool set for later sync/document ops. Undo still uses PencilKit’s `undoManager`.

## ADR-011 — Versioned document JSON with opaque drawing payload

**Status:** Accepted (Day 5)

**Decision:** Persist `NotebookDocument` as `.daydream.json` with `schemaVersion` and per-page `DrawingPayload` (`format` + `formatVersion` + bytes). PencilKit `dataRepresentation()` is a payload, not the schema.

**Why:** Backend/collaboration can version and migrate without depending on PKDrawing as the only understood format. Day 6 may move blobs into SQLite/files without changing the logical model.

## ADR-012 — System SQLite3 without a third-party ORM

**Status:** Accepted (Day 6)

**Decision:** Use Apple’s SQLite3 C API via a small `SQLiteDatabase` wrapper. Store drawings as page BLOBs. Migrate Day 5 JSON once, then treat SQLite as source of truth.

**Why:** Matches the stack requirement, avoids extra dependencies, and gives transactional integrity for multi-page saves. Library updates upsert rows instead of deleting all notebooks (which would CASCADE-wipe drawings).

## ADR-013 — PDF as page background + PencilKit overlay

**Status:** Accepted (Day 7)

**Decision:** Store original PDFs as files (`pdf_assets`). Each imported PDF page becomes a `PageDocument` with `pdfSource` and a rendered image under `PKCanvasView`. Annotations are PencilKit strokes, not PDFKit markup annotations. Export flattens PDF page + ink into a new single-page PDF.

**Why:** Keeps the drawing engine unified, persists ink in the existing document model, and avoids fighting PDFKit’s annotation model for Day 7 MVP.

## ADR-014 — JWT access + hashed refresh tokens

**Status:** Accepted (Day 8)

**Decision:** Use short-lived JWT access tokens and opaque refresh tokens stored as SHA-256 hashes in Postgres. Passwords hashed with bcrypt (cost 12). Server stores notebook/page **metadata** only; drawing blobs remain local until Day 9.

**Why:** Matches the Nest/Prisma stack, keeps credentials out of source control (`.env` gitignored), and preserves offline-first drawing performance.

## ADR-015 — Local object store with S3-style keys + pending_ops queue

**Status:** Accepted (Day 9)

**Decision:** Persist cloud document snapshots under a filesystem `STORAGE_ROOT` using S3-style object keys, with metadata in Postgres (`document_snapshots`). On device, queue uploads in SQLite `pending_ops` with coalescing and exponential backoff. Client and server share notebook UUIDs so backup/restore needs no ID mapping table yet.

**Why:** Delivers backup/restore without requiring MinIO/AWS in every dev environment, keeps the storage boundary swappable, and never blocks PencilKit on network I/O.

## ADR-016 — Native WebSocket rooms + append-only op log

**Status:** Accepted (Day 10)

**Decision:** Use NestJS `@nestjs/platform-ws` (not Socket.IO) so the iOS client can speak with `URLSessionWebSocketTask`. Persist collaboration updates in Postgres `document_operations` with client `opId` idempotency and server-assigned monotonic `sequence`. Keep live peer maps in process memory for Day 10.

**Why:** Matches ADR-005’s platform-independent op contract, avoids an extra Socket.IO dependency on Apple platforms, and gives multiple clients a shared session before Day 11 stroke rendering.

## ADR-017 — Debounced full-page drawing.replace for live ink

**Status:** Accepted (Day 11)

**Decision:** Broadcast page ink as debounced `drawing.replace` ops containing `format` / `formatVersion` / `dataBase64` (PencilKit `dataRepresentation`). Apply remotes through DocumentEngine with an `isApplyingRemote` guard and a `remoteDrawingToken` to refresh PKCanvasView. Use last server `sequence` wins per page for MVP; suppress duplicates via `opId`.

**Why:** Delivers two-user co-inking without blocking the canvas on the network and without inventing a stroke CRDT on Day 11. Delta/OT can replace full-page payloads later.

## ADR-018 — Disk-backed page thumbnails + SQLite library search

**Status:** Accepted (Day 12)

**Decision:** Generate low-res JPEG previews from page ink/PDF into the app Caches directory (`ThumbnailCache`), keyed by notebook/page/update stamp. Expose library search through SQLite `LIKE` queries rather than loading every document into memory. Keep favorites in UserDefaults for Day 12.

## ADR-019 — Hosted unit tests beside SoftPress/reduce-motion polish

**Status:** Accepted (Day 13)

**Decision:** Keep Day 13 polish in-app (reduce-motion theme helpers, soft press, diagnostics) and add a hosted `DayDreamTests` XCTest target for codec round-trips, wire-stable op enums, and SQLite smoke — rather than introducing UI snapshot tooling before TestFlight.

## ADR-020 — Info.plist / env staging endpoints for TestFlight

**Status:** Accepted (Day 14)

**Decision:** Keep simulator defaults at `127.0.0.1:3000`, and resolve device/TestFlight hosts through `ServerEnvironment` reading `DayDreamAPIBaseURL` + `DayDreamCollabWebSocketURL` (or `DAYDREAM_*` env vars). Ship privacy manifest + `ITSAppUsesNonExemptEncryption = false` with marketing version 1.0.0; actual App Store Connect upload remains a signed-team step outside the repo.

**Why:** Gives visible organization wins (search, sort, previews) without a heavy FTS/OCR dependency, and keeps library scrolling snappy with lazy thumbnail loads.
