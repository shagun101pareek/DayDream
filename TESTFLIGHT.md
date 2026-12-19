# TestFlight Prep — DayDream 1.0 MVP

Internal beta checklist for the Day 14 MVP candidate. Upload requires an Apple Developer Program team; this repo prepares the project, docs, and local verification so signing/upload is the remaining human step.

## What’s in the beta

- Offline-first PencilKit notebooks (pages, PDF annotate, export)
- Local SQLite persistence + pending sync queue
- NestJS auth, cloud document snapshots, live collaboration rooms
- Library search, favorites, sort, thumbnails
- Reduce-motion polish, diagnostics, unit tests

## Prerequisites

1. Apple Developer account + App Store Connect app record (`com.daydream.notebook`)
2. Xcode signed in with that team; set `DEVELOPMENT_TEAM` on the DayDream target
3. A reachable Nest backend for beta testers (not `127.0.0.1` on device)
4. Updated JWT secrets and HTTPS (or ATS exceptions only for controlled staging)

## Configure staging API (device / TestFlight)

In `DayDream/Resources/Info.plist` (or a Release xcconfig), set:

```xml
<key>DayDreamAPIBaseURL</key>
<string>https://api.example.com/api/v1</string>
<key>DayDreamCollabWebSocketURL</key>
<string>wss://api.example.com/collab</string>
```

Or inject at launch via environment:

```bash
DAYDREAM_API_BASE_URL=https://api.example.com/api/v1
DAYDREAM_COLLAB_WS_URL=wss://api.example.com/collab
```

Leave both empty for local simulator development (`127.0.0.1:3000`).

## Local verification (required before archive)

```bash
# Unit tests
xcodebuild -scheme DayDream \
  -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' \
  test

# Release build (simulator)
xcodebuild -scheme DayDream \
  -destination 'generic/platform=iOS Simulator' \
  -configuration Release build

# Backend smoke (optional, needs Docker)
cd backend && docker compose up -d postgres
npm install && npx prisma migrate deploy && npm run start:dev
```

Manual pass:

- [ ] Create notebook → draw → background app → reopen (ink persists)
- [ ] Import PDF → annotate → export page PDF
- [ ] Airplane mode: write, then reconnect + Sync
- [ ] Two clients: join same notebook, see remote ink / presence
- [ ] Settings → Run Integrity Check reports OK
- [ ] Search / favorites / sort behave as expected

## Archive & upload

1. Open `DayDream.xcodeproj` in Xcode
2. Select a real device or **Any iOS Device (arm64)**
3. Set Signing & Capabilities → your Team
4. Product → Archive
5. Distribute App → App Store Connect → Upload  
   Or CLI (after archive):

```bash
xcodebuild -scheme DayDream -destination 'generic/platform=iOS' \
  -configuration Release archive \
  -archivePath build/DayDream.xcarchive

xcodebuild -exportArchive \
  -archivePath build/DayDream.xcarchive \
  -exportOptionsPlist ExportOptions-TestFlight.plist \
  -exportPath build/export
```

6. In App Store Connect → TestFlight → add internal testers → submit for review if prompted
7. Paste What to Test from `RELEASE_NOTES.md`

## Signing notes

- Bundle ID: `com.daydream.notebook`
- Marketing version: `1.0.0` · Build: `14`
- Encryption export: `ITSAppUsesNonExemptEncryption = false` (HTTPS only; no custom crypto)
- Privacy manifest: `DayDream/Resources/PrivacyInfo.xcprivacy`

Without a paid team, archive/upload will fail — expected. Simulator Release + tests still prove the MVP is buildable.
