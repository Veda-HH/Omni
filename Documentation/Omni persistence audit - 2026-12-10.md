# Omni persistence audit — 2026-12-10

## Scope

Reviewed the current Omni app snapshot model, local recovery, shared Supabase synchronization, board history, links, slide membership, WorkTree references, Magic Building persistence, and the embedded Omni OS notepad. Checked the live Supabase schema, RLS policies, migration history, database logs, GitHub validation, and Cloudflare deployment.

## Fixes applied

- Canonicalized snapshot comparisons so PostgreSQL JSONB key ordering cannot create false item conflicts or trigger unnecessary local-backup recovery.
- Added stable IDs for new connectors; legacy connectors use their saved number as a stable fallback identity. Floating connector endpoints are included in merge identity.
- Allocated item and connector numbers in separate per-user number sequences to prevent simultaneous creations from colliding and confusing formula references.
- Fixed connector creation when pointer release occurs without a preceding snap update.
- Preserved attached connectors and WorkTree group references when duplicating slides, duplicating objects, or copying/pasting objects.
- Replaced stale board settings during snapshot/history restoration and recomputed z-order counters from restored items.
- Persisted legacy Magic Building migrations: generated interior-wall IDs and migrated legacy door/window wall positions are now saved.
- Changed board versioning so the version increments only when the board JSON data changes. Metadata-only updates no longer create gaps between versions and history.
- Added working restore controls to Shared History: each saved version can be fetched and restored to the live shared board, with a confirmation showing its date, editor, object count, and Magic Building count. The current board must finish saving before a restore can proceed.
- Preserved local Undo history across realtime shared-board updates, and made whole-board object deletion record before/after snapshots immediately so deleting a Magic Building can be undone.
- Kept the pending-sync marker attempt separate from the local snapshot write, so a local-storage quota error does not prevent the app from attempting to mark unsynced work.
- Added per-user local browser persistence for Omni OS Notepad notes.
- Aligned repository migration filenames with the versions already applied to Supabase.
- Added indexes for the workspace creator and board updater foreign keys.

## Database checks

- The workspace currently has two members.
- RLS policies restrict workspace, board, and history reads to workspace members; board writes are also member-scoped.
- The bootstrap RPC is not executable by ordinary authenticated users. The join RPC is intentionally executable by authenticated users, but checks the allowlisted email and owner workspace server-side.
- The current board snapshot has seven objects: one document, one drawing, one text object, one shape, one sheet, and two sticky notes. Item IDs are unique and there are no broken attached-link endpoints in the current snapshot.
- Supabase has 173 saved history snapshots, spanning versions 299–504. All have an items array; no duplicate item IDs or broken attached-link endpoints were found in the history snapshots.
- Historical snapshots include Magic Building and clock objects. Older Magic Building records include legacy layouts without a parts array and some parts without IDs; the app handles empty legacy parts and now persists required interior-wall/opening migrations when the building is built.
- The current board is version 504 and matches the latest saved history snapshot, version 504. Two earlier snapshots, versions 498 and 499, each contain both Magic Buildings (nine objects total); the current version contains seven objects and no Magic Buildings. Those older snapshots were intact but previously could not be restored from the History UI.
- No log messages containing the words error or fail were found across the Supabase log sources in the last 24 hours.

## Validation

- GitHub's inline JavaScript syntax workflow passed on the final app commit.
- Cloudflare Worker `omni` is deployed on version 110 with 100% traffic.
- Supabase migration files now match the applied migration versions.

## Remaining limitations / follow-up

- The current live board does not contain examples of every widget type. The code paths were audited, and historical data verifies several legacy types, but not every widget has been round-trip tested with a disposable browser session.
- A real browser/device end-to-end test of editing, closing/reopening, two-user simultaneous edits, and mobile interaction was not available during this audit.
- Omni OS Notepad is persisted per OS user in the current browser's local storage; it is not yet synchronized across devices.
- Supabase still reports two non-blocking warnings: leaked-password protection is disabled (Omni currently uses email OTP rather than password login), and the authenticated `join_omni_workspace` SECURITY DEFINER RPC is flagged because it is intentionally exposed for the server-side allowlist check. The new foreign-key indexes are currently reported as unused because the workspace tables are very small.
