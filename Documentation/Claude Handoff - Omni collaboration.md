# Claude Handoff — Omni collaboration, accounts, and persistence

**Repository:** `Veda-HH/Omni`  
**Production app:** https://omni.setless04.workers.dev  
**Main app file:** `OmniApp/index.html`  
**Primary backend:** Supabase project `dbnjjzgdryggdqcvzqmb`  
**Production branch:** `main`

This document explains the current Omni implementation and the recent collaboration work. Read this before editing the app. The goal is to continue the existing project safely, not rebuild it.

---

## 1. What Omni is and how to work on it

Omni is a private, shared workspace app currently implemented as one large HTML file. The existing interface and board data model are the starting point.

**Important working rules**
- Keep the current HTML app working. Do not rewrite it in React, Vue, another framework, or another language unless the owner explicitly asks.
- Make focused, incremental changes. Avoid unrelated redesigns.
- Treat `OmniApp/index.html` as the current application source of truth.
- Preserve existing board behavior, tools, serialization, and visual design unless a task specifically requires a change.
- Do not remove or rename existing data fields without a migration plan.
- Never put a Supabase service-role key, Cloudflare secret, SMTP password, or other secret in browser code or Git.
- Do not weaken Row Level Security (RLS) to make a feature work.
- After each change, validate the inline JavaScript syntax and inspect the final diff.
- Update `Documentation/App updates needed.md` when a feature is implemented, changed, or discovered to be incomplete.

The owner prefers simple explanations and one clear next step at a time. Explain technical changes in plain language.

## 2. Current architecture

### Frontend
- One HTML application: `OmniApp/index.html`.
- Hosted as a Cloudflare Worker at the production URL above.
- The browser loads the Supabase JavaScript v2 client and connects using the public/publishable key.
- The app uses email one-time passwords (OTP), currently eight digits.
- The app retains a browser-local recovery copy. Existing localStorage keys include `omni1` and legacy fallback `plane1`.

### Backend
Supabase stores the shared data and controls access.

Current public tables:
- `public.workspaces`: workspace records.
- `public.workspace_members`: which authenticated users belong to a workspace and their role.
- `public.board_states`: one JSONB board snapshot per workspace, with a version number and update metadata.

RLS is enabled. Authenticated members can read the workspace/board rows permitted by the policies. Board updates are version-checked by the app. A database trigger increments `board_states.version` and updates `updated_at`.

### Realtime
The app uses one Supabase Realtime channel per workspace:
- Postgres Changes listens for updates to that workspace's `board_states` row.
- Broadcast carries temporary pointer/cursor positions.
- Presence tracks who is currently connected.

These are three different things:
1. **Board persistence:** durable JSONB in Postgres.
2. **Board synchronization:** Postgres Changes notifies other open clients after a saved board update.
3. **Presence/cursors:** temporary Realtime information; it is not written into the board JSON.

Do not persist cursor coordinates in `board_states`.

## 3. Current account rules and onboarding

The app currently has an explicit allowlist:
- `setless04@gmail.com` — workspace owner.
- `bakunasjae@gmail.com` — approved member.

Registration is intentionally closed to everyone else. There is also a database Auth trigger enforcing the allowlist; this must not be replaced with frontend-only checks.

After OTP verification, the frontend calls:
```js
client.rpc('join_omni_workspace')
```

The database function:
- Requires an authenticated user.
- Checks the JWT email against the two approved addresses.
- Finds the workspace with the owner membership belonging to `setless04@gmail.com`.
- Adds the authenticated user to that workspace if not already a member.
- Gives the owner email the `owner` role and the second email the `member` role.
- Returns the workspace UUID.

Do not change this to an unrestricted public signup flow. If another person is invited in the future, update both the database allowlist and the frontend allowlist intentionally, and document the change.

The app's OTP request uses `signInWithOtp`; verification uses `verifyOtp({ email, token, type: 'email' })`. Supabase's email template must contain `{{ .Token }}` so it sends a numeric code. The current app expects eight digits. Do not change the OTP length without checking the Supabase Auth email/OTP configuration and template.

## 4. Shared board persistence — current behavior

The frontend's authenticated startup flow:
1. Verifies the user is on the allowlist.
2. Calls `join_omni_workspace`.
3. Reads the user's workspace membership.
4. Loads `board_states.data` and `board_states.version`.
5. Loads the remote board before enabling the authenticated app.

The existing board serialization functions are `dump()` and `load()`. Preserve their current schema. The serialized board includes fields such as `items`, `LK`, `B`, `uid`, `px`, `py`, and `z`.

When a remote board is empty/does not have the expected `items` array, the app can initialize it from the existing browser backup. It should not delete the local copy.

On edits:
- The app retains a local browser backup.
- It debounces remote saves (currently 700 ms) and retries temporary network/server failures with bounded exponential backoff; browser reconnect triggers a prompt retry.
- It updates `board_states` only when the stored version equals the client's last-known version.
- A successful database response advances the local version and shows a saved status.
- A version mismatch shows a conflict and offers a Load latest action. Do not silently overwrite another user's newer data.

**Known limitation:** this is whole-board snapshot synchronization, not field-level collaborative editing. The client attempts a three-way merge for edits to different items/settings; simultaneous changes to the same item/setting remain explicit conflicts and offer Load latest.

**Verification already performed:** a database query confirmed that the production Supabase project had one workspace, one owner membership, and a populated JSONB board row. At the time of that check the board was at version 4 and contained 7 items. This confirms data exists in the database, but does not replace end-to-end testing of edits, refreshes, and both accounts.

## 5. Live cursors

The app source contains Supabase Realtime Broadcast cursor handling:
- Pointer movement is throttled to roughly one message every 50 ms.
- Cursor coordinates are converted using the existing board coordinate helper `W(e)`.
- The remote cursor is rendered as a pointer and name label inside the board/world element.
- The current UI assigns a green cursor to `setless04@gmail.com` and an orange cursor to the other approved account.
- Cursor-leave messages remove the cursor.
- A stale-cursor timeout removes cursors that stop updating.
- Cursor messages are temporary; they must never trigger a board save.

**Important testing/implementation note:** inspect the current pointer event handler carefully. It currently checks `mode2` before broadcasting, so cursor sharing may be limited to the 3D mode. Confirm whether the intended experience is cursors in both 2D and 3D, then implement the correct coordinate conversion for each mode. Do not assume it is already correct in every view.

Also test pointer-leave, tab close, disconnect/reconnect, and two users moving at the same time. Avoid trusting a client-supplied email/name for authorization; the backend's authenticated identity is the authority.

## 6. Online users indicator

The app source now contains a top-right online-user indicator:
- `#omni-online` is the container.
- `#omni-online-label` displays the count.
- `#omni-online-list` displays one colored initial/avatar per user.
- `renderOnlineUsers()` reads `channel.presenceState()`.
- Presence sync/join/leave events refresh the display.
- Each avatar has a title tooltip with a display name and email.

This is based on Realtime Presence, not a database query. The count should represent active channel participants, not every account that exists.

**Testing required:** open the app in two separate browsers or devices using the two approved accounts. Confirm the indicator shows two users, drops to one after one signs out/closes the session, and updates after reconnecting. Confirm duplicate tabs/sessions are represented consistently.

The current display names are mapped in the frontend from the two approved email addresses (Veda and Psych). If display names later become editable, store them in an authenticated profile table and validate access; do not accept arbitrary identity claims from Broadcast payloads.

## 7. Deployment workflow

Cloudflare Workers Builds is connected to:
- GitHub repository: `Veda-HH/Omni`
- Production branch: `main`
- Deploy command: `npx wrangler deploy`
- Root directory: `/`
- Watch paths: `*`

A push to `main` should trigger a Cloudflare build/deployment. A GitHub commit does not, by itself, prove that production has been updated. Check the Cloudflare build result before telling the owner a change is live.

After a successful build:
1. Open https://omni.setless04.workers.dev.
2. Hard refresh with Ctrl+Shift+R.
3. Verify the expected UI/version.
4. Run the relevant real-user test.

Do not ask the owner to manually re-upload the HTML when the connected build pipeline can deploy from GitHub.

## 8. Current known work / acceptance tests

Before marking the collaboration work complete, test all of the following:

### Accounts
- [ ] Owner can request and verify an 8-digit OTP.
- [ ] `bakunasjae@gmail.com` can request and verify an 8-digit OTP.
- [ ] Both accounts join the same workspace.
- [ ] Any unapproved email is rejected by the database Auth trigger and cannot access workspace data.
- [ ] Owner/member roles are correct.

### Persistence and synchronization
- [ ] Edit a board item as the owner; wait for the saved status.
- [ ] Confirm the second account receives the update without refreshing.
- [ ] Refresh both browsers and confirm the same board is restored.
- [ ] Sign out/in and confirm the same board remains.
- [ ] Trigger a concurrent edit and verify the conflict guard prevents silent data loss.
- [ ] Confirm local recovery copy remains available.

### Presence and cursors
- [ ] Two connected users show as two online users in the top-right indicator.
- [ ] Signing out one user updates the count.
- [ ] Each user sees the other user's cursor and correct label/color.
- [ ] Cursors work in every intended board mode (2D and/or 3D).
- [ ] Cursor movement does not write to `board_states`.
- [ ] Disconnect/reconnect and tab-close behavior does not leave permanent ghost cursors.

### Build and quality
- [ ] Cloudflare production build succeeds.
- [ ] Validate inline JavaScript syntax.
- [ ] Check browser console for runtime errors.
- [ ] Test on desktop and a narrow/mobile viewport.
- [ ] Update `Documentation/App updates needed.md` with results and any remaining work.

## 9. Files to read before changing things

- `OmniApp/index.html` — current full app and all frontend integration.
- `supabase/migrations/20261208101800_omni_workspace_board_foundation.sql` — workspace, membership, board tables, RLS, and realtime publication.
- `supabase/migrations/20261208102500_harden_board_metadata_function.sql` — hardened board metadata trigger function.
- `supabase/migrations/20261208164000_secure_owner_bootstrap_and_signup.sql` — original first-owner bootstrap and initial signup restriction.
- `supabase/migrations/20261209062000_allowlisted_member_join.sql` — original approved second member and join function.
- `supabase/migrations/20261209090000_update_omni_member_email.sql` — updates the approved second account to `bakunasjae@gmail.com` in the Auth trigger and join function.
- `Documentation/App updates needed.md` — living product/implementation checklist.

## 10. Please do not assume these things are finished

- Live cursor behavior has been added to source but needs two-user testing and may currently be gated to 3D mode.
- The online-user indicator has been added to source but needs two-user Presence testing.
- The second account's authorization path has been added but the second user still needs to complete OTP registration and sign-in.
- Supabase has a populated board record, but end-to-end durability and simultaneous editing still need testing.
- A successful GitHub commit is not proof of a successful Cloudflare deployment. The current retry-save update is deployed as Worker version 76 at 100% traffic (2026-12-09 22:05:47 UTC).
- The app is not yet fully offline/self-hosted. It currently depends on Cloudflare, Supabase, and some external browser-loaded libraries.

**When continuing work, first inspect the current code and migrations, then make the smallest safe change, test it, and update the documentation.**


## 11. Collaboration performance, shared history, and cursor appearance (2026-12-09)
- Ordinary canvas panning and empty pointer releases no longer enqueue a remote board save. Viewport position/zoom are client-local and are excluded from the shared board JSON; board content, links, and background settings remain shared.
- Remote board writes are debounced and serialized. The client keeps a last-known remote base and attempts a three-way merge when users edit different board items or different background settings concurrently. If both users change the same item or the same background setting, the app keeps the local edit and surfaces an explicit conflict with a Load latest option. This is not full field-level collaborative editing.
- `public.board_history` stores accepted board snapshots by workspace/version and actor. It is readable only by workspace members and is published to Supabase Realtime. The app's History panel displays the latest 30 entries and a count.
- Cursor skins are a per-browser preference and are broadcast with temporary cursor messages; they are not part of board saves. Cursor broadcasts remain ephemeral and are not persisted.
- Board background preferences live in the shared `B` object and are applied by the normal remote board load path.
- New migrations: `20261209094500_omni_shared_board_history.sql` and `20261209220406_harden_board_history_trigger.sql`.
- **Not yet verified:** real two-account browser tests and the latest Cloudflare production deployment. Do not mark this complete until both are tested.


## 12. Follow-through on 2026-12-09
- Applied `20261209220406_harden_board_history_trigger`; direct client execution of `capture_board_history()` is revoked. The trigger still runs as its owner on board updates.
- Applied `20261209220608_revoke_unused_bootstrap_rpc`; the one-time `bootstrap_omni_workspace()` RPC is no longer executable by browser roles because the initial workspace is already provisioned.
- The remaining SECURITY DEFINER RPC, `join_omni_workspace()`, remains callable by authenticated users by design. It checks `auth.uid()` and the exact allowlisted JWT email before adding membership. Do not remove its grant without replacing the onboarding flow.
- The app now retries temporary remote save failures with bounded exponential backoff and retries promptly on the browser `online` event. A failed save remains locally backed up and is never reported as saved until the database confirms it.
- Remaining verification is end-to-end: both approved users must sign in in separate browsers, test live updates/conflicts/history/presence/cursors, and test mobile 2D/3D controls on physical devices.
