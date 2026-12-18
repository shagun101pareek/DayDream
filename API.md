# API

Backend work starts on **Day 8**. This document reserves the contract surface so the native client and NestJS service stay aligned.

## Base

- Transport: HTTPS REST + WebSockets (collaboration)
- Auth: token-based (exact scheme chosen Day 8; credentials never committed)
- Base path (planned): `/api/v1`

## Planned REST resources

| Area | Methods | Notes |
|------|---------|--------|
| Auth | `POST /auth/register`, `POST /auth/login`, `POST /auth/refresh` | Day 8 |
| Notebooks | `GET/POST /notebooks`, `GET/PATCH/DELETE /notebooks/:id` | Day 8 |
| Pages | `GET/POST /notebooks/:id/pages`, `PATCH/DELETE /pages/:id` | Day 8 |
| Documents | `PUT/GET` document payloads / snapshots via signed URLs | Day 9 |
| Sharing | invitations + permission updates | Day 10+ |

## Planned WebSocket

- Room join with notebook authorization
- Operation broadcast (`op_id`, `document_id`, `actor_id`, `sequence`, `payload`)
- Presence / cursors
- Reconnect + replay from last acknowledged sequence

## Client expectations

- Drawing must not await these APIs.
- Sync layer owns retries and pending queues.
- Operation payloads must not require PencilKit types on the server.

## Status

No HTTP server is running in Day 1. Endpoints above are design placeholders until Day 8 implementation.
