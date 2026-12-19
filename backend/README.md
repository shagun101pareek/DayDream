# DayDream Backend

NestJS + Prisma + PostgreSQL API for authentication, notebooks, page metadata, document sync, and collaboration rooms.

## Quick start

```bash
# 1. Start Postgres
docker compose up -d postgres

# 2. Install & migrate
cp .env.example .env   # if needed
npm install
npx prisma migrate deploy
npm run start:dev
```

API base: `http://localhost:3000/api/v1`

Health: `GET /api/v1/health`

Object files land in `STORAGE_ROOT` (default `./storage`).

## Auth

- `POST /api/v1/auth/register` `{ email, password, displayName }`
- `POST /api/v1/auth/login` `{ email, password }`
- `POST /api/v1/auth/refresh` `{ refreshToken }`
- `GET /api/v1/auth/me` (Bearer access token)

## Sync (Day 9)

- `GET /api/v1/sync/notebooks/:id` — snapshot metadata
- `PUT /api/v1/sync/notebooks/:id/document` — upload `DocumentCodec` JSON body
- `GET /api/v1/sync/notebooks/:id/document` — download snapshot bytes

## Collaboration (Day 10)

- WebSocket: `ws://localhost:3000/collab?token=<accessToken>`
- `GET /api/v1/collab/notebooks/:id` — room status + peers
- `GET /api/v1/collab/notebooks/:id/ops?afterSequence=0` — op replay

All notebook, page, sync, and collab REST routes require `Authorization: Bearer <accessToken>`.

See root `API.md` for the full contract.
