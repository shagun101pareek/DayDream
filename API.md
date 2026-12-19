# API

Day 11 backend under `backend/`. Base path: `/api/v1`.

## Base

- Transport: HTTP (local) / HTTPS (production) + WebSocket collaboration
- Auth: JWT access token + refresh token (hashed at rest)
- Default local URL: `http://127.0.0.1:3000/api/v1`
- Collab WS: `ws://127.0.0.1:3000/collab?token=<accessToken>`
- Object storage: local filesystem with S3-style keys (`STORAGE_ROOT`, default `./storage`)

## Health

| Method | Path | Auth |
|--------|------|------|
| GET | `/health` | No |

## Auth

| Method | Path | Body | Auth |
|--------|------|------|------|
| POST | `/auth/register` | `{ email, password, displayName }` | No |
| POST | `/auth/login` | `{ email, password }` | No |
| POST | `/auth/refresh` | `{ refreshToken }` | No |
| GET | `/auth/me` | — | Bearer |

## Notebooks / Pages

See Day 8 routes: `/notebooks`, `/notebooks/:id/pages`, `/pages/:id`.

## Sync (document snapshots) — Day 9

| Method | Path | Auth |
|--------|------|------|
| GET | `/sync/notebooks/:notebookId` | Bearer |
| PUT | `/sync/notebooks/:notebookId/document` | Bearer |
| GET | `/sync/notebooks/:notebookId/document` | Bearer |

## Collaboration — Day 10

### REST

| Method | Path | Auth | Notes |
|--------|------|------|-------|
| GET | `/collab/notebooks/:notebookId` | Bearer | Room status: latest sequence, op count, live peers |
| GET | `/collab/notebooks/:notebookId/ops?afterSequence=N` | Bearer | Replay persisted ops |

### WebSocket (`/collab`)

Connect with `?token=<JWT>`. Messages use Nest WS envelopes:

```json
{ "event": "<name>", "data": { } }
```

| Event (client → server) | Data | Result |
|-------------------------|------|--------|
| `join` | `{ notebookId, afterSequence? }` | `joined` with peers + ops replay |
| `leave` | `{}` | `left` |
| `op` | Document op | `op.ack` + broadcast `op` to peers |
| `ping` | `{}` | `pong` |

| Event (server → client) | Meaning |
|-------------------------|---------|
| `connected` | Auth OK |
| `joined` | Room joined; includes `peers`, `latestSequence`, `ops` |
| `peers` | Peer list changed |
| `op` | Remote document operation |
| `presence` | Ephemeral presence (`userId`, `displayName`, `pageId`) |
| `op.ack` | Your op accepted (sequence assigned) |
| `error` | Auth / authorization / validation failure |

### Document operation contract

Platform-independent. No PencilKit types on the wire.

```json
{
  "opId": "client-uuid",
  "documentId": "notebook-uuid",
  "kind": "page.add",
  "pageId": "page-uuid",
  "payload": { },
  "clientTime": "ISO-8601"
}
```

Persisted kinds: `page.add`, `page.delete`, `page.reorder`, `drawing.replace`, `doc.meta`.  
Ephemeral: `presence.ping` (acked, not stored; broadcast as `presence`).

`drawing.replace` payload:

```json
{
  "format": "apple.pencilkit",
  "formatVersion": 1,
  "dataBase64": "..."
}
```

Server assigns monotonic `sequence` per notebook. Duplicate `opId` returns the original sequence (`duplicate: true`).

## Client expectations

- Drawing must not await REST or WebSocket round-trips.
- Sync layer owns backup retries; collab layer owns live rooms + op log.
- Clients debounce drawing broadcasts (~700ms) and suppress duplicate / self ops.

## Native app

- Settings → Cloud / Sync / Collaboration
- Editor joins the room when signed in; presence bar + live session chip
- Page add/delete and debounced drawing replace emit ops; remotes refresh the canvas
