# DayDream 1.0.0 (14) — Internal TestFlight

## What to Test

1. **Library** — Create, rename, duplicate, delete notebooks; folders; favorites; search; sort.
2. **Drawing** — Pen / pencil / highlighter / eraser, colors, width, undo/redo, zoom/pan, finger vs Pencil.
3. **Pages** — Add pages, strip navigation, Go to Page, PDF import + annotate + export.
4. **Offline** — Write with network off; confirm autosave; turn network on and Sync pending ops.
5. **Cloud** — Register/login in Settings; upload/restore a notebook snapshot.
6. **Live collab** — Two signed-in devices in the same notebook; ink + presence chips.
7. **Diagnostics** — Settings → Run Integrity Check should report OK.

## Known limits

- macOS target not included (iPhone + iPad only)
- Handwriting OCR / full-text ink search not included
- Collaboration ink is last-sequence-wins full-page replace (not CRDT stroke merge)
- Production object storage is filesystem-backed; swap for S3/MinIO before public launch
- Device builds need a non-localhost API host configured in Info.plist

## Thanks

DayDream MVP — lavender, bubbly, cozy notes for iPad + Apple Pencil.
