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
