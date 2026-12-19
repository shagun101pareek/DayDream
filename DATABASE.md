# Database

## Local (client) — Day 6–9

| Store | Purpose | Status |
|-------|---------|--------|
| `Application Support/DayDream/daydream.sqlite` | Library metadata + documents + drawing BLOBs + pending ops | **Active** |
| Legacy `library.json` / `Documents/*.daydream.json` | Day 2–5 format; migrated once then renamed `*.migrated` | Migrated |

**Rule:** Local writes must succeed offline. Never discard local document changes because of network failure.

### SQLite schema (`PRAGMA user_version = 3`)

- `meta` — key/value (migration flags)
- `folders` — id, name, timestamps
- `notebooks` — id, title, cover_style, folder_id, timestamps
- `documents` — notebook_id PK, schema_major/minor, title, page size, timestamps
- `pages` — id, notebook_id, page_index, size, background, drawing_format/version, **drawing_blob**, text/image JSON, `pdf_asset_id`, `pdf_page_index`, timestamps
- `pdf_assets` — id, notebook_id, original_filename, relative_path, page_count, created_at
- `pending_ops` — id, document_id, op_type, payload, created_at, retry_count, last_error, next_attempt_at (**Day 9**)

PDF files: `Application Support/DayDream/PDFs/{notebookID}/{assetID}.pdf`

Foreign keys:

- `notebooks.folder_id` → `folders` (`ON DELETE SET NULL`)
- `documents.notebook_id` → `notebooks` (`ON DELETE CASCADE`)
- `pages.notebook_id` → `documents` (`ON DELETE CASCADE`)
- `pdf_assets.notebook_id` → `notebooks` (`ON DELETE CASCADE`)

Drawing payload remains logically `apple.pencilkit` / formatVersion `1` inside the BLOB columns. Document schema version is **1.1**.

### Integrity

`PersistenceServing.verifyIntegrity()` reports notebook/document/page counts and orphan pages.

### Pending ops (Day 9)

- Coalesced `upload_document` ops per notebook
- Exponential backoff via `next_attempt_at` / `retry_count`
- Processed by `SyncService` when signed in (never on the canvas hot path)

### Search & previews (Day 12)

- `searchLibrary(query:)` matches notebook titles, folder names, and page `text_objects_json`
- `notebookPageStats()` aggregates page/ink/PDF counts for library cards
- Thumbnail JPEGs cached under Caches/`DayDreamThumbnails/`
- Favorites stored in `UserDefaults` (`daydream.library.favorites`)

## Server (PostgreSQL + Prisma) — Day 8–9

Prisma schema: `backend/prisma/schema.prisma`  
Migrations: `20260318120000_init`, `20260318130000_document_snapshots`

| Table | Purpose |
|-------|---------|
| `users` | Accounts (email + password hash) |
| `refresh_tokens` | Hashed refresh tokens |
| `workspaces` | Personal workspace created on register |
| `workspace_members` | OWNER / EDITOR / VIEWER |
| `notebooks` | Cloud notebook metadata |
| `pages` | Page metadata + `content_revision` |
| `document_snapshots` | Cloud blob metadata (object key, revision, size, checksum) |
| `document_operations` | Append-only collab op log (`op_id`, `sequence`, `kind`, `payload`) |

### Object storage (Day 9)

Local filesystem under `STORAGE_ROOT` (default `./storage`) with S3-style keys:

- `notebooks/{notebookId}/document.json` — full `DocumentCodec` snapshot

Designed to swap for MinIO / Amazon S3 without changing sync controllers.

### Collaboration op log (Day 10)

- Unique `(notebook_id, op_id)` for idempotency
- Unique `(notebook_id, sequence)` for total order
- JSON `payload` is platform-independent

Live peer membership is in-memory on the API process (Redis presence deferred).

Redis (compose profile `full`) — later:

- Caching, transient presence, background coordination
