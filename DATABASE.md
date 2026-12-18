# Database

## Local (client) — Days 1–7

| Store | Purpose | Status |
|-------|---------|--------|
| In-memory cache via `LocalPersistenceService` | Day 1 composition stub | Present |
| SQLite (or confirmed file store) | Notebook metadata, page index, drawing blobs | Day 6 |
| SwiftData (optional) | Lightweight metadata if it fits cleanly | Evaluate Day 6 |
| Application Support / Documents files | Large drawing payloads, imported PDFs | Day 6–7 |

**Rule:** Local writes must succeed offline. Never discard local document changes because of network failure.

### Planned local entities (Day 6)

- `notebooks` — id, title, cover, folder_id, timestamps, sync_revision
- `pages` — id, notebook_id, index, dimensions, background, drawing_blob_ref, version
- `folders` — id, name, parent_id
- `pending_ops` — id, document_id, payload, created_at, retry_count (Day 9)

Exact schema will be written when persistence is implemented and kept under version control.

## Server (PostgreSQL + Prisma) — Day 8+

PostgreSQL stores:

- Users, workspaces
- Notebooks, pages (metadata)
- Permissions, invitations
- Document metadata, version history metadata

Object storage (S3-compatible) stores:

- PDF files, images, attachments
- Document snapshots / exports

Redis:

- Caching, transient presence, background coordination

Prisma migrations are mandatory once the backend lands. This file will list tables and relations after Day 8 schema creation.
