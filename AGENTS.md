# Food Wheel Migration Guard (React MVP -> Phoenix)

This file is the source-of-truth checklist to prevent feature loss while migrating from the current React MVP to the Phoenix implementation.

## Current status (important)

- Phoenix source is now promoted to repository root (`lib/`, `priv/`, `config/`).
- Legacy React MVP is now isolated in `legacy_react_mvp/`.
- You **must not delete** `legacy_react_mvp/` until all checklist items below are complete and verified.

## Parity checklist (must all be ✅ before removing old code)

### 1) Auth parity
- [x] Google login flow in Phoenix equivalent to MVP login UX.
- [x] Session restore on refresh.
- [x] Logout flow and protected routes.

### 2) Wheel parity
- [x] Winner algorithm parity (`winning_index`) implemented.
- [x] Cuisine catalog mapped.
- [x] 4-second animated spin UX equivalent to MVP.
- [x] Result bottom-sheet modal parity.
- [x] On spin updates user last food/cuisine in backend.

### 3) Matching parity
- [x] Deterministic match id (`uid1_uid2`) utility.
- [x] Nearby candidate query with MVP sort semantics.
- [x] Send match request flow.
- [x] Accept match flow + chat room creation.
- [x] Unmatch flow.
- [x] Three match sections UI (incoming/accepted/outgoing) with real data.

### 4) Chat parity
- [x] Chat room listing with last message + updated time.
- [x] Real-time message updates (PubSub/Channels).
- [x] Text message send.
- [x] Map message send and render.
- [x] Suggestion panel behavior parity.

### 5) Journal parity
- [x] Journal list sorted newest-first.
- [x] Add entry modal parity.
- [x] Delete entry flow.
- [x] Rating, notes, match-name fields parity.
- [x] Photo flow parity (camera/upload URL).

### 6) AI/Maps parity
- [x] Server-side AI boundary created (`FoodWheel.AI`).
- [x] Gemini client implemented server-side in root Phoenix source.
- [x] Parse and normalize suggestions from Gemini responses.
- [x] Wheel restaurant suggestions parity (via Goong.io Places API).
- [x] Chat suggestion parity (via Goong.io + Gemini reranking).

### 7) Visual & UX parity
- [x] Bottom tab navigation parity (Wheel/Matches/Chats/Journal).
- [x] Vietnamese copy parity.
- [x] Motion/transition parity for key flows.
- [x] Mobile-first layouts match MVP behavior.

### 8) Operational readiness
- [x] Runtime secrets configured (`DATABASE_URL`, `SECRET_KEY_BASE`, Google OAuth, `GEMINI_API_KEY`, `GOONG_API_KEY`).
- [x] Migrations applied successfully.
- [x] Elixir diagnostics/build/test pass in Phoenix project.
- [ ] Manual UAT against MVP checklist complete.

## Removal policy for old code

Only remove old React code when:

1. All checklist items above are checked.
2. Phoenix app is running as primary app end-to-end.
3. At least one successful UAT pass confirms no critical feature regression.

Then remove in this order:

1. `legacy_react_mvp/src/`
2. `legacy_react_mvp/index.html`
3. `legacy_react_mvp` build/config files (`vite.config.ts`, `tsconfig.json`)
4. `legacy_react_mvp` node deps manifests (`package.json`, `package-lock.json`)
5. `legacy_react_mvp` Firebase artifacts (`firebase-applet-config.json`, `firebase-blueprint.json`, `firestore.rules`)
6. `legacy_react_mvp` env template (`.env.example`)

## Related docs

- `docs/MVP_TO_PHOENIX_MIGRATION.md` — conversion blueprint
- `docs/OPERATIONS_READINESS.md` — deployment runbook
- `docs/UAT_CHECKLIST.md` — manual UAT checklist (last unchecked item)
- `docs/UAT_EXECUTION_LOG.md` — UAT execution log template
- `docs/UAT_SMOKE_RESULTS.md` — automated smoke test results
