# App updates needed

This is the living checklist of changes required to turn the current HTML Omni board into the shared, persistent Omni app. Keep this file updated as requirements are agreed, implemented, or deferred.

## Current target

- [x] Keep the existing HTML app as the starting point. Do not rewrite it in another language or replace its interface just to get Level 1 working. The current file is now stored at `OmniApp/index.html`.
- [ ] Get the app online for free and make it accessible to Veda and Psych.
- [ ] Make board data persistent and shared between both users.
- [ ] Support **live synchronization**: when one person changes the board, the other person's open app should receive and display the change automatically, without refreshing.
- [ ] Keep access private to individually authenticated users who have been invited. The app URL itself must not grant access.

## Implemented foundation (2026-12-08)

- [x] Created and applied the initial Supabase database foundation in project `dbnjjzgdryggdqcvzqmb` (PostgreSQL 17, region us-west-2).
- [x] Created `public.workspaces`, `public.workspace_members`, and `public.board_states` with row-level security enabled.
- [x] Added member-only read/write policies for shared board state and enabled Realtime Postgres Changes for `board_states`.
- [x] Added a board version counter and update timestamp trigger; hardened its function search path.
- [x] Committed both database migrations under `supabase/migrations/`.
- [ ] Create the first authenticated user, provision the initial workspace and owner membership, and add Psych as an invited member. No users, workspace, memberships, or board data exist yet.
- [ ] Add the Supabase browser client, login UI, shared-board load/save, and realtime subscription to `OmniApp/index.html`.

**Important implementation detail:** the database foundation deliberately does not allow browser clients to create workspaces or membership rows. The first workspace and its owner/member records must be provisioned through a trusted administrative path before normal app sign-in can load a board. Do not weaken RLS to make onboarding easier.

## App changes

### 1. Replace device-only persistence with shared persistence

- [ ] The current app saves its board to browser `localStorage` using the key `omni1` (and can fall back to `plane1` when loading). This means each browser/device currently has its own separate board.
- [ ] Connect the app to a shared remote database so both users load and save the same board.
- [ ] Keep the existing board structure and serialization logic where practical. The current `dump()` function serializes `items`, `LK`, `B`, `uid`, `px`, `py`, and `z`; the current `load()` function rebuilds the board from that data.
- [ ] On startup, authenticate the user, retrieve the shared board, and then load it into the existing app. The current HTML currently builds starter/demo objects before it checks localStorage; the new startup flow must wait for the authenticated shared-board result before showing/seeding a board.
- [ ] Save changes to the shared database rather than relying only on `localStorage`.
- [ ] Do not let first-run starter content overwrite an existing shared board.
- [ ] Preserve the existing Copy board JSON and Load board JSON tools as manual backup/import options unless there is a clear reason to improve them.

### 2. Live synchronization between users

- [ ] Subscribe to database changes so updates made by either user are received automatically by the other user's open app.
- [ ] Apply incoming changes to the visible board without requiring a refresh.
- [ ] Avoid infinite save/notification loops: applying a remote update must not immediately be treated as a new local edit and written back again.
- [ ] Avoid silently losing edits when both users make changes around the same time. Use a revision/version check or another explicit conflict strategy; do not rely on blind last-write-wins for whole-board JSON.
- [ ] Show a useful connection/sync status, including when the app is offline, reconnecting, or unable to save.
- [ ] Retry or safely queue appropriate saves after a temporary connection failure, without claiming a save succeeded before the database confirms it.

### 3. Accounts and privacy

- [ ] Add individual sign-in for Veda and Psych.
- [ ] Restrict registration/access to invited people; do not allow arbitrary visitors to create accounts or read the board.
- [ ] Enforce access rules in the database itself (for example, row-level security), not only by hiding UI or checking permissions in browser JavaScript.
- [ ] Keep private credentials and server-only secrets out of the HTML/JavaScript shipped to browsers and out of the Git repository.
- [ ] Use only the public client key in the browser, with strict database policies. Never put a service-role/admin key in client-side code.
- [ ] Design permissions so private and shared spaces can be added later, without building a complicated permission system before it is needed.

### 4. Images and board data

- [ ] Inspect how board images are stored before choosing the final database format. The current app can store image data as data URLs in item `src` fields.
- [ ] Avoid making the shared board record excessively large by placing image files in suitable object/file storage and keeping references in the board data, if needed.
- [ ] Preserve existing images when migrating the current board.
- [ ] Test import/export with boards containing images as well as ordinary items.

### 5. Migration and data safety

- [ ] Provide a one-time way to transfer the existing browser's `omni1` board into the shared database. Keep the existing localStorage data untouched until the remote copy is confirmed.
- [ ] Before migration, allow the user to export/download a JSON backup of the current board.
- [ ] Make migration safe to repeat or clearly prevent accidental duplicate/overwrite behavior.
- [ ] Keep a manual JSON export/import path for recovery.
- [ ] Plan database backups or another recovery process; do not assume the free hosting/database tier automatically provides backups.

## Level 1 hosting direction

These are the current proposed choices, not accounts or services that have already been created:

- [ ] Static hosting: Cloudflare Pages, using the existing private GitHub repository as the source.
- [ ] Shared database and authentication: Supabase (PostgreSQL, Auth, and Realtime).
- [ ] Keep the initial setup on free tiers where practical.
- [ ] Confirm current free-tier limits and inactivity/pause behavior before depending on a provider.
- [ ] Deploy the app only after authentication and database access policies are in place and tested.

## Testing checklist

- [ ] Veda and Psych can sign in using separate accounts.
- [ ] An uninvited person cannot sign in, read board data, or write board data.
- [ ] Both users load the same saved board on different devices/browsers.
- [ ] A change made by Veda appears on Psych's already-open app without refreshing, and vice versa.
- [ ] Changes remain after closing and reopening either browser.
- [ ] Simultaneous edits do not silently erase one another.
- [ ] A temporary internet/database outage is clearly reported and does not falsely report unsaved changes as saved.
- [ ] Existing board content, positions, links, and images survive migration.
- [ ] JSON export and import still work.
- [ ] Starter/default content appears only when there is genuinely no existing board.

## Later goals — not part of the immediate Level 1 build

Keep these in mind when choosing the design, but do not delay getting the current HTML app online to implement them:

- [ ] Gradually move hosting and services onto hardware we own (Level 2).
- [ ] Work toward self-hosted database, authentication, storage, and app hosting.
- [ ] Support local-network use when the internet is unavailable.
- [ ] Eventually design for offline operation, redundant hardware/storage/power, and recovery without mandatory third-party services (Level 3).

## Implementation notes for Claude

When working on this app:

1. Read this file and the current HTML app before changing code.
2. Treat the current HTML as the source of truth for the existing interface and behavior. Make focused changes; do not redesign or rewrite it without permission.
3. First map the current save/load flow (`save()`, `load()`, `dump()`, startup initialization, and the `omni1`/`plane1` localStorage logic).
4. Explain the proposed changes and identify any required service setup or user decisions before making changes that could affect existing data.
5. Preserve the current board format where practical, and include a safe migration path from localStorage.
6. Implement authentication and database security policies before exposing shared data online. Never put privileged secrets in browser code or commit them.
7. Implement live updates with a deliberate conflict strategy. Test two separate browser sessions, not just one.
8. Make changes in small, testable steps. After each step, report files changed, what was tested, what remains, and any manual setup required.
9. Do not mark a checklist item complete until the behavior has actually been implemented and verified.
10. Do not silently change product requirements. Ask one clear question when a decision is genuinely required.

## Status / decisions

- **Live sync:** Chosen — updates should appear automatically on the other user's open app.
- **Current app:** Existing single-file HTML app; retain it as the Level 1 starting point.
- **Initial users:** Veda and Psych, with invited users potentially supported later.
- **Immediate priority:** Level 1 only. Self-hosting and offline/local-network operation are later goals.
- **Not done yet:** No hosting project or authentication accounts have been created. The database schema and security foundation exist, but no workspace or board data has been provisioned and the HTML app is not yet connected to Supabase. Live sync is not implemented.
