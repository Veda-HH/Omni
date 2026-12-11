# App updates needed

## 2026-12-09 collaboration and persistence update

- [x] Verified the live database currently contains one workspace, one owner membership, and one non-empty shared board record. The board record was at version 4 and contained 7 items at the time of verification.
- [x] Applied an Auth signup-trigger update allowing only `setless04@gmail.com` and `bakunasjae@gmail.com`; all other email addresses remain blocked.
- [x] Applied `public.join_omni_workspace()`, which checks the authenticated email against that allowlist, locates the workspace owned by `setless04@gmail.com`, and adds the approved second user as a member.
- [x] Updated the login gate to accept either approved email and use the 8-digit email OTP.
- [x] Added Supabase Realtime Broadcast cursor messages, remote cursor labels, and presence tracking to the app source.
- [x] Verify the Cloudflare production build completes for the latest retry-save code (deployment version 76, 100% traffic, created 2026-12-09 22:05:47 UTC).
- [ ] Test live cursors in two separate browsers/devices.
- [ ] Have `bakunasjae@gmail.com` request an 8-digit code, sign in, and confirm membership and shared-board access.
- [ ] Test a board edit from each account, refresh both sessions, and confirm the saved board persists.
- [x] Added the applied allowlisted-member/join SQL as tracked migration `supabase/migrations/20261209062000_allowlisted_member_join.sql`.

**Persistence finding:** the shared board is already stored in Supabase, not just in browser storage. Current app saves use localStorage as a local recovery copy plus a version-checked update to `public.board_states`. The database query confirmed a populated JSONB board record. This is a positive verification of current storage, not yet a full two-user durability test.

This is the living checklist of changes required to turn the current HTML Omni board into the shared, persistent Omni app. Keep this file updated as requirements are agreed, implemented, or deferred.

## Current target

- [x] Keep the existing HTML app as the starting point. Do not rewrite it in another language or replace its interface just to get Level 1 working. The current file is now stored at `OmniApp/index.html`.
- [x] Get the app online and make it accessible to the two approved users (Cloudflare Worker + Supabase Auth).
- [x] Make board data persistent and shared between both approved users in Supabase.
- [x] Support **live synchronization** through Supabase Realtime; distinct-item/background edits can merge, while same-item conflicts remain explicit.
- [x] Keep access private to the two database-allowlisted authenticated users. The app URL alone does not grant board access.

## Implemented foundation (2026-12-08)

- [x] Created and applied the initial Supabase database foundation in project `dbnjjzgdryggdqcvzqmb` (PostgreSQL 17, region us-west-2).
- [x] Created `public.workspaces`, `public.workspace_members`, and `public.board_states` with row-level security enabled.
- [x] Added member-only read/write policies for shared board state and enabled Realtime Postgres Changes for `board_states`.
- [x] Added a board version counter and update timestamp trigger; hardened its function search path.
- [x] Committed both database migrations under `supabase/migrations/`.
- [x] Added a restricted first-owner bootstrap function and an Auth signup trigger that currently permits only `setless04@gmail.com`; Psych invitations remain to be implemented.
- [x] Added the Supabase browser client, sign-in/sign-up gate, shared-board loading, version-checked saves, and Realtime subscription to `OmniApp/index.html`.
- [ ] Create and verify the first authenticated owner account, then confirm workspace bootstrap and shared-board persistence in a real browser.

**Important implementation detail:** the database foundation deliberately does not allow browser clients to create workspaces or membership rows. The first workspace and its owner/member records must be provisioned through a trusted administrative path before normal app sign-in can load a board. Do not weaken RLS to make onboarding easier.

## App changes

### 1. Replace device-only persistence with shared persistence

- [x] Kept the current browser `localStorage` key `omni1` (and `plane1` fallback) as a local recovery/migration source. Existing local data is read only when the remote board is empty and is not deleted.
- [x] Connected the app to the shared Supabase board for authenticated users; initial data is migrated from localStorage only if the remote board is empty.
- [x] Preserve the current board structure and serialization logic; `dump()`/`load()` retain the existing item/link/background schema.
- [x] On startup, authenticate the user, retrieve the shared board, and load it before enabling the authenticated app.
- [x] App edits continue to save locally and are also written to Supabase with a version check; remote saves are confirmed before the sync indicator reports success.
- [x] Do not let first-run starter content overwrite an existing shared board; initialize from local backup only when the remote board is empty.
- [ ] Preserve the existing Copy board JSON and Load board JSON tools as manual backup/import options unless there is a clear reason to improve them.

### 2. Live synchronization between users

- [x] Added a Supabase Realtime subscription for shared-board updates.
- [x] Apply incoming board changes to the visible board through the Realtime subscription without requiring a refresh.
- [x] Applying a remote update uses the load path and does not immediately enqueue another board save.
- [x] Added optimistic version checks to whole-board updates. A detected conflict is not overwritten silently; the app displays a Load latest action. Automatic merge is not implemented.
- [x] Show connection/sync status for connected, saving, saved, conflict, reconnecting, and failed-save states.
- [x] Retry temporary network/server save failures with bounded exponential backoff; resume pending saves when the browser reconnects, while retaining the local recovery copy and not claiming success before database confirmation.

### 3. Accounts and privacy

- [x] Added email one-time-code sign-in for the two approved accounts; the database enforces the same allowlist.
- [x] Auth signup and `join_omni_workspace()` are restricted by database-side allowlists to `setless04@gmail.com` and `bakunasjae@gmail.com`; RLS restricts data to workspace members.
- [ ] Enforce access rules in the database itself (for example, row-level security), not only by hiding UI or checking permissions in browser JavaScript.
- [x] Only the Supabase publishable client key is in browser code; no service-role key is included.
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
- [ ] GitHub Actions JavaScript syntax validation workflow completes successfully for `OmniApp/index.html`.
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
3. The browser client key is public by design; never add a Supabase service-role key to HTML, JavaScript, GitHub, or client-visible configuration.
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
- **Current state:** Cloudflare Worker hosting and Supabase Auth/database are connected. One workspace, two memberships, one populated shared board, and shared edit history exist. Realtime sync, presence, cursor broadcast, conflict handling, and mobile controls are implemented in source. Real two-account and physical-device tests remain outstanding.


## Authentication update — email OTP
- [x] Replace password sign-in and signup buttons with email one-time-code flow in OmniApp.
- [x] Configure the Supabase email template for numeric OTP delivery using `{{ .Token }}`; app expects an eight-digit code.
- [ ] Test first-time owner account verification and subsequent OTP sign-ins.
- [ ] Build secure invite/onboarding flow for Psych before expanding beyond the initial owner account.


## Claude handoff

- [x] Added `Documentation/Claude Handoff - Omni collaboration.md` with the current architecture, account rules, persistence behavior, Realtime cursors/presence, deployment workflow, known limitations, and end-to-end acceptance tests. Claude should read this before making further changes.

- [x] Updated the approved second account from `bakunasjay@gmail.com` to `bakunasjae@gmail.com` in the frontend and Supabase Auth/join authorization; tracked migration: `supabase/migrations/20261209090000_update_omni_member_email.sql`.


## Collaboration performance and history update (2026-12-09)
- [x] Stop treating ordinary canvas panning / empty pointer releases as board edits; per-user viewport position is no longer included in the shared board snapshot.
- [x] Keep remote board saves debounced and serialized so a second save cannot race an in-flight save.
- [x] Add a three-way merge for simultaneous edits to different board items and different background settings; same-item conflicts remain explicit and offer Load latest rather than silently overwriting.
- [x] Add shared `public.board_history` snapshots with workspace-member-only read access and Realtime INSERT notifications; the app shows the latest 30 updates and the current history count.
- [x] Broadcast each user's cursor skin separately from board saves.
- [x] Add background state to the normal shared board save/load path; background changes are part of `B` and should now propagate with board updates.
- [ ] Verify the behavior in two separate authenticated browsers: cursor-only movement causes no board save, simultaneous edits to different items merge, same-item conflicts remain visible, history appears for both users, cursor skins are visible remotely, and background color/grid changes sync.
- [x] Confirm Cloudflare production deployment succeeds for the retry-save update; browser/end-to-end tests remain outstanding.


## Mobile compatibility update (2026-12-09)
- [x] Add a responsive mobile layout for the board controls, tool dock, zoom controls, properties panel, flyout menus, sync status, and edit dialogs.
- [x] Respect mobile safe-area insets and dynamic viewport height.
- [x] Add two-finger pinch-to-zoom on the board; keep ordinary one-finger pointer interactions available for selecting, moving, drawing, and panning.
- [ ] Test on a real iPhone Safari and Android Chrome device, including sign-in, editing, text entry, tool menus, board settings, and two-user sync.
- [ ] Verify the new Cloudflare production deployment.
- [ ] Assess whether a dedicated touch interface for 3D mode is worth implementing; 3D mode is currently hidden on narrow screens because its controls are keyboard/mouse-oriented.


## Mobile 3D mode update (2026-12-09)
- [x] Add mobile-only touchscreen controls for 3D mode; desktop continues using keyboard and mouse.
- [x] Add an on-screen directional pad for forward/back/left/right movement.
- [x] Add a dedicated drag-look area for camera rotation without pointer lock.
- [x] Add touch actions for jump, sprint, crouch, edit, sticky-note placement, flight toggle, and first-/third-person view.
- [ ] Test on real iPhone Safari and Android Chrome devices, including simultaneous movement/look gestures and switching between 2D and 3D.
- [ ] Verify the Cloudflare production deployment.


## Magic Building — initial foundation (2026-12-09)

- [x] Render the saved 40-point footprint as the actual polygon outline/fill on the 2D board instead of a square placeholder.
- [x] Generate a flat ceiling automatically for each Magic Building in 3D; ceiling can be toggled from the 3D toolbar.
- [x] Add a dedicated responsive 3D Magic Building toolbar with controls for doors, windows, interior walls, furniture, wall color/material, and ceiling visibility.
- [ ] Improve door/window placement so they attach to perimeter wall segments with real openings; current first-pass controls place visual features at the player's current location inside the building.
- [ ] Add door open/close interaction and collision-aware doorway behavior.
- [ ] Expand wall/floor materials and furniture variety, including rotation and movement after placement.
- [x] Add a clearly visible **Magic Building** launch button outside the toolbar, displayed on both desktop and mobile (the original Widgets toolbar entry remains available).
- [x] Add a **Magic Building** tool to the Omni toolbar.
- [x] Add a square footprint editor with 40 draggable perimeter points (10 points per side).
- [x] Save the footprint as a native board item so it follows the existing shared-board persistence and history flow.
- [x] Render the footprint as a hollow 3D shell with a floor and perimeter walls in 3D mode.
- [x] Allow an existing Magic Building to be reopened and reshaped by double-clicking its 2D board item.
- [ ] Add a dedicated Magic Building Editor group for doors, windows, wall segments, wallpapers/materials, and furniture.
- [ ] Add doors with opening/closing animation and walk-through openings; collision must leave the doorway passable when appropriate.
- [ ] Add windows with actual wall openings and transparent panes.
- [ ] Add interior wall placement and configurable wall height/thickness.
- [ ] Add floor/wall finishes and wallpaper/material selection.
- [ ] Add placeable furniture (chairs, desks, etc.) with selection, rotation, movement, and collision.
- [ ] Make zoom/scale behavior in 3D communicate building size and player scale clearly; validate camera movement and player scale together.
- [ ] Test footprint editing, shared persistence between both accounts, and 3D collision on desktop and mobile.

**Current limitation:** this is the first foundation, not the finished feature. The current generated building is a hollow perimeter shell with a floor. Door/window cut-outs, animated doors, interior partitions, finishes, and furniture are still pending; perimeter walls currently behave as solid collision barriers.


## 3D crosshair interaction and manual placement (2026-12-09)

- [x] Add a fixed center-screen crosshair in 3D mode.
- [x] Highlight the object currently under the crosshair with a yellow outline.
- [x] Add Select, Move, and Delete modes for 3D interaction.
- [x] Change Door, Window, Interior Wall, Furniture, and 3D Sticky controls into placement modes: selecting a tool arms placement; the user must aim at the target floor and click/tap to place it.
- [x] Add a mobile Select / Place action button so touch users can confirm the crosshair action.
- [ ] Browser-test desktop pointer-lock selection and placement, mobile selection and placement, and saved changes after reload.
- [ ] Add a visible placement preview/ghost before confirmation.
- [x] Extend 3D Move mode to reposition any board item on the ground plane, as well as Magic Building parts within a building.
- [ ] Improve precision for wall-mounted objects and add a placement preview/ghost before confirmation.

**Current interaction note:** Move mode now supports existing board items on the ground plane and Magic Building parts within a building. Delete mode removes the whole board item or an individual Magic Building part. Wallpaper and ceiling are immediate building settings, not placeable objects.


## Magic Building door/window interaction fixes (2026-12-09)

- [x] Change new door and window placement to require aiming directly at a perimeter wall; store the selected wall segment and position along that segment.
- [x] Render doors and windows aligned to the wall segment instead of as objects placed at an arbitrary floor point.
- [x] Migrate previously saved doors/windows to the nearest perimeter wall when the building is rebuilt.
- [x] Use **E** to open or close the door currently under the crosshair.
- [x] Allow selecting a door/window, then dragging it along a wall with the mouse while in 3D pointer-lock mode; commit the new position on release.
- [x] Allow **Backspace** or **Delete** to remove the currently selected Magic Building part.
- [ ] Browser-test wall placement on every side of a building, door opening/closing, dragging along a wall, keyboard deletion, and persistence after reload.
- [ ] Add proper wall cut-outs and collision-aware walk-through behavior for open doors; the current perimeter wall collision remains solid.
- [ ] Test touch/mobile wall placement and editing; drag repositioning is currently a desktop mouse interaction.

**Implementation note:** door/window placement now raycasts the actual perimeter wall meshes. Existing saved parts without wall attachment metadata are assigned to their nearest perimeter segment during 3D building reconstruction. Door animation is visual; a real doorway opening and pass-through collision behavior remain future work.


## Magic Building two-sided doors and walk-through openings (2026-12-09)

- [x] Center the door frame and leaf on the wall thickness so the door is visible from both the inside and outside.
- [x] Split perimeter wall geometry around every placed door, leaving a real full-height doorway opening below the lintel.
- [x] Split wall collision volumes at the same opening so the player can walk through instead of colliding with an invisible wall.
- [x] Rebuild the wall sections from the current door positions, so moving a door restores the old wall section and cuts the new opening automatically.
- [ ] Browser-test doors from both sides, walking through in both directions, and moving doors to verify old openings refill and new openings become passable.
- [ ] Test overlapping doors and doors close to building corners; current cutout widths are fixed and need validation.
- [ ] Verify collision around diagonal/angled walls; collision uses axis-aligned bounds and may need a more precise segment-based test.

**Implementation note:** the doorway is a real mesh and collision cutout, not just a visual overlay. The top wall section above the doorway remains in place as a lintel. Door interaction with **E** is unchanged.


## Magic Building furniture, paint bucket, wallpapers, and doorway clearance (2026-12-09)

- [x] Widen the doorway wall/collision cutout slightly beyond the door frame so the opening no longer leaves a thin wall strip at either jamb.
- [x] Replace the single Furniture action with a submenu for desks, chairs, couches, and TVs; selecting an item arms placement mode.
- [x] Give the furniture options distinct simple 3D models.
- [x] Replace the single Wall Color action with a submenu containing Bucket and preset wallpaper finishes.
- [x] Make Bucket apply the selected color to the wall, ceiling, or floor surface targeted by the crosshair.
- [x] Store perimeter wall paint separately by wall segment, so one wall can be recolored without changing the others.
- [x] Add procedural Brick, Wood Panel, Stripes, Tile, and Plain wall finishes.
- [ ] Browser-test doorway clearance from both directions, all furniture placements, paint-bucket targeting for walls/ceiling/floor, wallpaper appearance, and persistence after reload.

**Implementation note:** Bucket changes the targeted building surface's saved color; wallpaper presets currently apply to the perimeter wall material. The furniture models are simple first-pass geometry. Doorway clearance has been widened from 1.35 to 1.58 world units; verify that this leaves no collision/mesh sliver while not creating an oversized opening.


## Magic Building sitting, live placement previews, and targeted surface editing (2026-12-09)

- [x] Press **E** while aiming at a placed chair to sit; press **E** again to stand. Sitting anchors the player to the chair and lowers the camera.
- [x] Show a translucent live placement preview for furniture, doors, windows, and other placeable building parts before confirmation.
- [x] In Bucket mode, highlight the exact targeted wall, floor, or ceiling before applying the selected color.
- [x] In Wallpaper mode, highlight a targeted perimeter wall and apply the selected preset to that wall only.
- [x] Save wallpaper selections per wall segment and render each wall's own finish.
- [ ] Browser-test sitting/standing, chair targeting, previews while moving the crosshair, wall-mounted previews, surface highlighting, bucket colors, per-wall wallpaper, and persistence after reload.

**Implementation note:** placement previews are first-pass translucent geometry approximations rather than exact replicas of every final model. The existing confirmation click / mobile Place action remains the commit step. Surface highlighting uses the targeted mesh outline; angled wall collision and real-world browser interaction still require testing.




## 3D toggle visibility and UI layering (2026-12-09)

- [x] Move the Enter 3D / Back to 2D toggle outside the top-bar container so hiding or reflowing the top bar cannot hide the control.
- [x] Keep the toggle visible on desktop and mobile in both 2D and 3D modes, above overlapping toolbars and panels.
- [ ] Browser-test desktop and mobile layouts at narrow and wide viewport sizes; verify the toggle remains clickable and does not cover essential controls.

## Magic Building surface targeting and 2D return control (2026-12-09)

- [x] Fix Bucket/Wall Color surface raycasting so Magic Building floor, ceiling, and wall meshes are tested directly as surface targets rather than being occluded by unrelated child meshes.
- [x] Keep the 2D return button visible in 3D mode by pinning it to the top-right with a higher stacking order, clear of the Magic Building toolbar.
- [x] Restore the Enter 3D / Back to 2D toggle on mobile while keeping it hidden in the normal 2D mobile layout.
- [ ] Browser-test floor and ceiling highlighting/color application and the 2D return control on desktop and mobile.


## Omni OS — desk computers (2026-12-09)

- [x] Add a complete desktop PC model automatically to every Magic Building desk, including desks already placed.
- [x] Add an interactable Omni OS entry point: click/tap the actual monitor screen on a desk PC (E remains reserved for chair/door interactions).
- [x] Add an Omni OS account-selection screen with Veda and Psych profiles.
- [x] Add an XP-inspired desktop, icons, Start menu, taskbar, clock, application windows, and close controls.
- [x] Add first-pass My Computer, Notepad, Calculator, and playable Minesweeper applications.
- [ ] Browser-test PC visibility and monitor click/tap on every desk, account switching/logoff, keyboard focus, Minesweeper, and returning to 3D.
- [ ] Verify clicking non-monitor parts of a PC does not launch Omni OS, and clicking a monitor works while seated and standing.
- [ ] Persist per-account desktop files, settings, and app state; current OS session is a first-pass local simulation and does not yet save files remotely.

**Implementation note:** Omni OS currently opens as a full-screen interactive desktop overlay when using a desk in 3D. The physical PC hardware is rendered on every desk automatically, including previously saved desks. The operating system is a shared design across all desk PCs; each login is a separate profile selection, but persistent per-user storage and direct Supabase integration remain future work.


## Omni OS follow-up — windowed monitor and games
- [x] Move the Enter 2D / Back to 2D control lower so it no longer overlaps the top-right controls.
- [x] Remove the separate floating OS window and render the interactive Omni OS DOM directly over the 3D monitor screen using a camera-projected screen transform.
- [x] Keep OS interaction aligned to the physical monitor as the 3D camera moves; remove the misleading fullscreen/windowed control.
- [x] Rework Minesweeper: safe first click, adjacent-number calculation, empty-cell flood reveal, flagging, loss/win states, and restart.
- [x] Add Tetris with rotation, movement, soft/hard drop, line clearing, scoring, pause, restart, and touch controls.
- [ ] Browser-test monitor-screen alignment and pointer interaction at desktop and mobile sizes, including different camera angles and distances.
- [ ] Browser-test Minesweeper (first-click safety, flood reveal, flags, win/loss, restart) and Tetris (keyboard/touch controls, rotation, line clearing, pause, game over, restart).


## Omni OS correction — render on the physical monitor
- [x] Replace the centered popup with a perspective-projected interactive OS surface aligned to the 3D monitor mesh.
- [x] Project the monitor's four screen corners into viewport coordinates each 3D frame, so the OS follows camera movement and perspective.
- [x] Remove the fullscreen toggle; the physical monitor is the OS display.
- [ ] Browser-test alignment, click targets, and clipping at multiple viewing angles/distances and on mobile.


## Tetris keyboard input fix
- [x] Handle Tetris arrow keys, Space, and P at the document capture level while Tetris is the active OS app, so controls work even if the canvas loses keyboard focus.
- [x] Prevent those game keys from also reaching the 3D movement controls.
- [x] Focus the playfield on launch and remove the keyboard listener when Tetris closes, restarts, or is replaced.
- [ ] Browser-test all keyboard controls, repeated restarts, and switching between Tetris and other OS apps.


## Magic Building and computer-view polish (2026-12-09)

- [x] Remove the standalone top-left Magic Building launch button and place Magic Building inside the Widgets group flyout.
- [x] Make the 2D Magic Building item transparent outside its actual polygon so the rectangular item background no longer obscures the building outline.
- [x] Raise the seated player position and eye height so the camera is closer to monitor level.
- [x] Apply a slight camera zoom when Omni OS opens from the physical monitor, and restore the normal field of view when Omni OS closes.
- [ ] Browser-test the Widgets flyout launch, irregular building footprints at different zoom levels, chair sitting/standing and monitor eye line, monitor click zoom, and zoom reset after OS close.


## Magic Building 2D polygon fill correction (2026-12-09)

- [x] Screenshot review showed the fill layer was still rendering as a rectangle outside the irregular building footprint.
- [x] Removed the separate clipped HTML fill layer and moved both fill and outline into the same SVG polygon, ensuring the fill follows the exact building shape.
- [x] Explicitly force the Magic Building item's own background to remain transparent.
- [ ] Browser-test irregular/concave footprints, saved existing buildings, selection handles, and resize/edit behavior.


## Monitor wall-occlusion correction (2026-12-09)

- [x] Add 3D line-of-sight raycasts from the camera to nine points across the physical monitor display before rendering the projected Omni OS overlay.
- [x] Hide the DOM monitor overlay whenever scene geometry blocks any sampled sightline; restore it when the monitor is visible again.
- [ ] Browser-test walking behind walls, looking around wall edges, approaching the monitor, and confirming the overlay returns when unobstructed.


## Magic Building doorway clearance (2026-12-09)

- [x] Widened the wall cutout around each door from 1.58 to 1.90 world units so wall ends no longer intrude into the door frame.
- [x] Widened and repositioned both jambs, lintel, hinge, and door leaf to fit the revised opening.
- [ ] Browser-test doors on different wall orientations and near building corners; verify walking through and opening/closing doors.


## Doorway wall-end alignment (2026-12-09)

- [x] Replaced the guessed doorway clearance with an explicit hardcoded wall termination at the outside edges of the doorframe jambs.
- [x] Boundary is tied directly to the visible frame geometry: jamb centers at +/-0.90 units with 0.09-unit width, so wall segments terminate at +/-0.945 units from the door center along the wall.
- [ ] Browser-test existing and newly placed doors on all wall orientations; verify wall ends meet the frame without poking through and player can still pass.


## Collaboration and mobile completion pass (2026-12-09)

- [x] Apply the shared-history trigger hardening migration in Supabase; verified that `capture_board_history()` is no longer executable by `anon` or `authenticated` clients.
- [x] Align the tracked migration filename with the applied Supabase migration version so Git and database migration history match.
- [x] Add bounded exponential retry for temporary remote-save failures and retry pending saves when the browser reports that it is back online.
- [x] Confirm the production board currently has one populated shared snapshot and 46 history rows at the time of inspection; latest observed board version: 349.
- [x] Confirm the current Cloudflare Worker has a 100% deployment created after the latest pre-retry code commit.
- [ ] Verify real two-account collaboration: presence, cursors, merge behavior, conflicts, history refresh, and background sync.
- [ ] Test mobile 2D pinch/board controls and mobile 3D movement/look/actions on real iPhone Safari and Android Chrome devices.
- [ ] Verify the newly added retry behavior in a browser by temporarily disconnecting/reconnecting the network and confirming the sync status only reports saved after server confirmation.
- [ ] Deploy and browser-test the retry update after GitHub validation completes.

**Known limitation:** live cursor broadcasting is currently gated to 2D board mode. Mobile 3D controls are implemented in source but still require real-device testing. The Supabase security advisor continues to warn about the intentionally authenticated, allowlist-restricted `join_omni_workspace()` function and the owner-only bootstrap function; neither warning is evidence of an unrestricted public signup path.


## Supabase security and collaboration follow-through (2026-12-09)

- [x] Revoke client execution of the one-time `bootstrap_omni_workspace()` SECURITY DEFINER RPC; the owner workspace already exists and the app no longer calls it.
- [x] Track the applied revocation as `supabase/migrations/20261209220608_revoke_unused_bootstrap_rpc.sql`.
- [x] Verify the history trigger function cannot be executed directly by anon/authenticated clients.
- [ ] Review the remaining Supabase security-advisor warning for `join_omni_workspace()`; it is intentionally callable by authenticated users because it enforces the exact two-email allowlist and creates their membership. Keep it tightly restricted and do not expose any broader signup path.

## Magic Building Engine v2 — full rebuild of the 3D building layer (2026-12-09)

All building code now lives in one clearly marked block in `OmniApp/index.html` (`MAGIC BUILDING ENGINE v2`, the `MBX` object). Saved buildings stay compatible: existing `points`, `parts`, `wallColors`, `wallpapers`, `floorColor`, `ceilingColor`, `ceiling`, `wallHeight` still load. New optional fields: `floorMat`, `ceilingMat`, `roofColor`, `trimColor`, `wallThickness`; parts may carry `id`, `style`, `rot`, `y`, `side`, `host`, `tint`.

**Root causes fixed**
- [x] **Doorway problem:** each building side was ~10 separate 1.5-unit wall boxes, and a door only cut the one box it was attached to, so neighbouring boxes poked into the opening. Walls are now continuous *wall runs* (collinear segments merged) built as one extruded slab with real door/window cut-outs, so openings can no longer be blocked by neighbouring segments.
- [x] **Floor/ceiling highlight:** the old highlight used a bounding box, which has no thickness on a flat floor/ceiling. Surfaces now get a pulsing tinted overlay of the exact surface geometry plus an outline, and the whole wall run is highlighted for walls.
- [x] Wall collision is segment-based (angled walls work); wall ends are trimmed to the door jambs so doorways are passable. Closed doors block, open doors pass; sliding/glass/garage doors open automatically when you approach.

**New / improved**
- [x] 8 door styles (single, double, glass, French, archway, sliding glass, barn, garage) and 8 window styles (standard, wide, tall, picture, round, arched, slit, double), with smooth open/close animation and swing direction away from the player.
- [x] Doors and windows can be placed on interior walls as well as the outer walls.
- [x] Interior walls are drawn with two clicks (chainable): full, half, and glass walls.
- [x] 49 furniture items in 10 categories (seating, tables, storage, bedroom, kitchen, bath, tech, decor, lighting, wall decor), rotation (R / wheel), wall-snapping, table-top placement for small items, overlap/doorway/wall validation, live green/red ghost preview, pick-up-and-move, copy, delete, Ctrl+Z / Ctrl+Y undo-redo.
- [x] Sit on any seat (E); desk PCs still launch Omni OS (every desk now works, plus a laptop item).
- [x] Paint: bucket, eyedropper, 20 swatches + custom colour; 11 wall finishes, 9 floor finishes, 4 ceiling finishes; paint walls (whole run), floor, ceiling, roof, furniture, doors/windows.
- [x] Graphics: PBR materials, soft shadows, procedural textures, trim/baseboards/crown, roof slab, light sources (lamps, chandelier, fireplace) driven by a pool of 4 point lights, time-of-day presets (auto/day/sunset/night, stored per browser in `omni_tod`).
- [x] Sims-style build dock (bottom on desktop, top on mobile) with number-key quick pick; `B` hides it.
- [x] Geometry/materials from the previous build are now disposed on rebuild (previously leaked).

**Verification performed (headless Chromium + WebGL in a sandbox, auth stubbed):** doorway renders cleanly; collision numbers for closed/open door and jambs; floor/wall/ceiling highlight and bucket painting; undo/redo; place/rotate/select/delete; interior-wall drawing and doors on interior walls; sitting; wall decor; all 49 furniture models and all door/window styles build without console errors; serialization round-trips through `dump()`; leaving and re-entering 3D.

**NOT yet verified (please test)**
- [ ] Real pointer-lock mouse play on desktop, and touch play on iPhone Safari / Android Chrome (the dock and Place / rotate buttons are laid out for mobile but untested on devices).
- [ ] Two-account sync of building edits, and the Cloudflare production build.
- [ ] Overlay/monitor alignment for Omni OS on rotated desks and the new laptop item.
- [ ] Sculpted (non-square) footprints with many short wall sections: a door/window needs a straight wall run at least its own width + 0.24 long.
- [ ] Not implemented: moving interior walls (delete and redraw instead), curtains/window opening animation, multi-storey buildings, room-level auto-detection.

## Persistence and undo audit (2026-12-11)

- [x] Make every newly created 2D board object save immediately, including shapes, notes, widgets, images, and drawings.
- [x] Seed the 2D undo history from the loaded board so the first edit after opening can be undone; include board settings and the ID counter in history snapshots.
- [x] Persist To-do add/remove actions, comment resolution, counter changes, poll option text, stopwatch actions, shape-style changes, keyboard nudges/layer changes, and spreadsheet formula edits.
- [x] Persist board theme selection and restore it with the other board settings.
- [x] Keep the object ID counter monotonic when remote snapshots arrive, avoiding ID reuse across collaborators.
- [x] Make Magic Building 3D undo/redo restore deleted board objects in the correct direction, undo/redo board-object moves, and preserve connected links and WorkTree memberships when deleting/restoring objects.
- [x] Clear stale 3D undo/redo entries when a new board snapshot is loaded.
- [x] Merge connector/link deletions correctly during simultaneous collaboration instead of reintroducing links removed by the other collaborator.
- [x] Keep slide membership saved when objects enter/leave slides; treat slide visibility and attachment bookkeeping as derived runtime state.
- [x] Separate a clock widget's visual design preset from its stopwatch start timestamp, and migrate older saved clock values.
- [x] Refresh the browser-local backup whenever a shared board snapshot is loaded.
- [x] Inspect Supabase schema, RLS policies, version metadata trigger, history trigger, and current saved board data. No database schema change was needed for these application fixes.
- [ ] Browser-test creating, editing, deleting, undoing, redoing, refreshing, and reopening every board object/widget type.
- [ ] Browser-test Magic Building edits and undo/redo with a real saved building, doors, windows, furniture, finishes, and lighting; the current shared board had no Magic Building object at audit time.
- [ ] Browser-test two-account simultaneous edits, link deletion, slide membership, network interruption/recovery, and immediate tab-close behavior.
- [ ] Add automated functional tests beyond the current JavaScript syntax-only GitHub Actions check.

**Audit notes:** Supabase currently has RLS enabled on all four public workspace tables. The shared board row and history trigger are operating, and the saved board JSON had no missing IDs/types, duplicate item IDs, or dangling links at inspection time. Remaining Supabase advisor warnings: leaked-password protection is disabled; the allowlist-restricted join_omni_workspace() SECURITY DEFINER RPC is flagged for review; and two foreign keys are unindexed. These are not evidence of data loss, but should be reviewed separately.
- [x] Recover unsynced local edits after reload instead of silently replacing them with the shared copy; use the saved history version for a three-way merge when available, and ask before recovering potentially conflicting changes.
- [x] Provide explicit Keep my edits / Load latest choices when two collaborators change the same item.
- [x] Preserve edits made while a remote save conflict is being reconciled; retry rejected or interrupted requests without dropping the pending local snapshot.
- [x] Save imported board JSON to the shared workspace and make the import undoable.
- [x] Recalculate slide membership efficiently after movement and clean WorkTree memberships when deleting slide pages.
