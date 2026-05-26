# Food Wheel MVP → Elixir/Phoenix Conversion Document

## 1) What the current MVP is (source-backed summary)

The current app is a **single-page React + Vite + TypeScript** application with almost all product logic in `src/App.tsx`.

- Entry flow: `index.html` → `src/main.tsx` → `src/App.tsx`
- Auth/data: Firebase Auth + Firestore via client SDK (`src/firebase.ts`)
- AI/restaurant suggestions: `@google/genai` called directly from client using `GEMINI_API_KEY`
- UX pattern: mobile-first, bottom tab navigation, animated modals/wheel/chat interactions

Core product concept that must be preserved:

1. Spin a cuisine wheel to decide what to eat.
2. Find nearby users with similar cuisine/food intent.
3. Send/accept match requests.
4. Chat with matched users and share map-based restaurant suggestions.
5. Save food memories in a journal (photo, rating, notes, companion).

---

## 2) MVP feature inventory and behavior contract (must keep)

### A. Authentication
- Google sign-in and sign-out.
- Unauthenticated users see a dedicated login screen.

### B. Wheel tab (`Vòng quay`)
- Cuisine filter chips.
- 6-slice animated wheel with center **GO** button.
- 4-second spin animation.
- Winner computed from spin degrees using deterministic formula.
- After spin:
  - Save `lastFood` + `lastCuisine` for current user.
  - Fetch nearby restaurants for winning food.
  - Fetch nearby users with same cuisine (and prioritize same food).
- Show bottom-sheet result modal with:
  - Winning food
  - Nearby users (with match status actions)
  - Restaurant suggestions + map directions

### C. Matches tab (`Kết đôi`)
- Sections:
  - Incoming pending requests
  - Accepted matches
  - Outgoing pending requests
- Actions:
  - Accept match
  - Cancel/unmatch
  - Jump to chat

### D. Chats tab (`Tin nhắn`)
- Chat list view + active chat view.
- Real-time messages.
- Text messages + map messages.
- Restaurant suggestion panel in chat:
  - Generate suggestions from AI
  - Send suggestion as a map message

### E. Journal tab (`Nhật ký`)
- List journal entries sorted by most recent.
- Add entry via bottom-sheet modal.
- Camera capture + optional image URL.
- Fields: restaurant, food, rating, companion, notes.
- Delete journal entry.

### F. UX language and visual feel to preserve
- Vietnamese product copy and labels.
- Bottom tab navigation with icon + text.
- Rounded cards, soft shadows, white/light-gray base, red accent (`#FF4757`).
- Smooth transitions for modal open/close, wheel spin, and in-chat suggestion panel.

---

## 3) Current data model (Firestore) → Phoenix/Postgres model

## Firestore collections used now
- `users_public` (doc id: uid)
- `users_private` (doc id: uid)
- `matches` (doc id: deterministic `uid1_uid2`)
- `chats` (doc id: same as match id)
- `chats/{chat_id}/messages`
- `journal`

## Proposed Postgres schema (Ecto)

### `users`
- `id` (uuid)
- `google_uid` (unique)
- `email`
- `display_name`
- `photo_url`
- `lat`, `lng` (decimal)
- `last_food`
- `last_cuisine`
- timestamps

### `matches`
- `id` (string, deterministic `uid1_uid2`)
- `user_a_id` (fk users)
- `user_b_id` (fk users)
- `food`
- `cuisine`
- `status` (`pending | accepted`)
- `requested_by_user_id` (fk users)
- timestamps

### `chats`
- `id` (string; same as match id)
- `match_id` (fk matches, unique)
- `last_message`
- `updated_at`

### `messages`
- `id` (uuid)
- `chat_id` (fk chats)
- `sender_user_id` (fk users)
- `type` (`text | map`)
- `text`
- `restaurant_name` (nullable)
- `restaurant_url` (nullable)
- timestamps

### `journal_entries`
- `id` (uuid)
- `user_id` (fk users)
- `restaurant_name`
- `food_name`
- `photo_url` (nullable)
- `rating` (1..5)
- `notes` (nullable)
- `match_name` (nullable)
- timestamps

---

## 4) Target Phoenix architecture

## Phoenix stack recommendation
- Phoenix 1.7+
- LiveView for interactive UI parity
- Ecto + Postgres
- Phoenix.PubSub for real-time updates
- Ueberauth Google strategy for login
- Finch or Req for server-side HTTP calls (Gemini)

## Contexts
- `FoodWheel.Accounts`
  - OAuth login user upsert
  - user profile + location + recent food/cuisine updates
- `FoodWheel.Matching`
  - request match / accept / unmatch
  - nearby-user discovery with sorting rules
- `FoodWheel.Chat`
  - chat lifecycle
  - real-time messaging
  - map-message events
- `FoodWheel.Journal`
  - CRUD for journal entries
- `FoodWheel.AI`
  - server-side Gemini integration
  - normalize response to app-friendly structure

## LiveViews / Components
- `WheelLive`
  - cuisine chips, wheel render, spin action, result modal
- `MatchesLive`
  - three sections + actions
- `ChatsLive`
  - list view + active chat + suggestions panel
- `JournalLive`
  - list + add-entry modal + upload/camera hook
- Shared components:
  - tab bar, profile avatar, modal shell, restaurant card

---

## 5) Direct logic mappings from React to Elixir

## Spin winner algorithm (preserve exactly)

```elixir
def winning_index(extra_degrees) do
  actual = rem(extra_degrees, 360)
  div(rem(rem(360 - actual, 360) + 33, 360), 60)
end
```

Use the same algorithm so the visual spin result and selected winner match the MVP behavior.

## Deterministic match id

```elixir
def match_id(uid_a, uid_b) do
  [uid_a, uid_b] |> Enum.sort() |> Enum.join("_")
end
```

## Nearby user sorting behavior
Sort users by:
1. exact `last_food == winner_food` first
2. then most recent update

## Chat suggestion generation behavior
- If both users prefer same food: top suggestions for one food.
- If different: split suggestions across both foods.

---

## 6) Gemini/Maps migration (critical security change)

Current MVP calls Gemini directly from browser. In Phoenix version:

1. Move Gemini calls to server-side module `FoodWheel.AI.GeminiClient`.
2. Keep `GEMINI_API_KEY` only on server env (never exposed to client).
3. Return normalized payload:

```json
[
  {"name": "Restaurant A", "url": "...", "address": "..."}
]
```

4. LiveViews call context functions, not external APIs directly.

---

## 7) Real-time parity design

Replace Firestore `onSnapshot` with PubSub topics:

- `user:<user_id>:matches`
- `user:<user_id>:chats`
- `chat:<chat_id>:messages`
- `user:<user_id>:journal`

When writes happen, broadcast updates to relevant topics and patch LiveView assigns.

---

## 8) UI parity guidelines (keep concept + feel)

Use Phoenix + Tailwind and preserve:

- Tab structure and information architecture (Wheel / Matches / Chats / Journal)
- Vietnamese labels and emotional tone
- Color accents (`#FF4757`) and rounded component language
- Bottom-sheet modals and animation timing (notably 4s spin)
- Match-status button semantics: `KẾT ĐÔI`, `ĐÃ GỬI`, `NHẮN TIN`

For wheel animation and camera capture, use LiveView JS hooks where needed.

---

## 9) Step-by-step conversion plan

## Phase 1 — Foundation
1. Create Phoenix app with LiveView + Tailwind.
2. Add Google OAuth login.
3. Add core DB schemas and migrations.

## Phase 2 — Backend domains
1. Implement Accounts + Matching + Chat + Journal contexts.
2. Add PubSub events for match/chat/journal updates.
3. Add AI context and Gemini client wrapper.

## Phase 3 — UI migration by tab
1. Build WheelLive first (core concept).
2. Build MatchesLive.
3. Build ChatsLive with real-time messaging.
4. Build JournalLive with photo flow.

## Phase 4 — Behavior parity & hardening
1. Verify winner algorithm parity.
2. Verify deterministic match/chat ids.
3. Verify all status transitions and modal flows.
4. Add tests (contexts + LiveView integration).

---

## 10) Suggested Phoenix module skeleton

```text
lib/food_wheel/
  accounts/
    accounts.ex
    user.ex
  matching/
    matching.ex
    match.ex
  chat/
    chat.ex
    room.ex
    message.ex
  journal/
    journal.ex
    entry.ex
  ai/
    ai.ex
    gemini_client.ex

lib/food_wheel_web/live/
  wheel_live.ex
  matches_live.ex
  chats_live.ex
  journal_live.ex
  components/
    tab_bar_component.ex
    modal_component.ex
    wheel_component.ex
```

---

## 11) Acceptance checklist for the Elixir version

- [ ] User can sign in with Google and see same login/app flow.
- [ ] Wheel spin behavior and winner selection match MVP.
- [ ] Nearby users are discovered and sorted the same way.
- [ ] Match request / accept / cancel states behave identically.
- [ ] Real-time chat works for text and map messages.
- [ ] AI restaurant suggestions appear in wheel and chat contexts.
- [ ] Journal create/list/delete + rating + image works.
- [ ] UI structure, copy, and emotional design are preserved.
- [ ] No API keys are exposed in client code.

---

## 12) Notes and assumptions

- This conversion blueprint keeps your **product concept and UI behavior** intact while moving implementation to Phoenix.
- The largest intentional change is security architecture: Gemini calls move server-side.
- Firebase auth/data can be fully replaced by Postgres + Phoenix contexts, or migrated in stages if needed.

---

## 13) Executable Phase 1 assets generated in this repo

I generated a concrete starter package at repository root:

`lib/`, `priv/`, `config/`

Contents include:

- Ecto schemas and context modules:
  - `lib/food_wheel/accounts*`
  - `lib/food_wheel/matching*`
  - `lib/food_wheel/chat*`
  - `lib/food_wheel/journal*`
  - `lib/food_wheel/ai*`
- Deterministic ID helper:
  - `lib/food_wheel/ids.ex`
- Postgres migration template:
  - `priv/repo/migrations/20260420123000_create_food_wheel_core_tables.exs`
- LiveView router snippet:
  - `lib/food_wheel_web/router_live_routes.snippet.ex`
- Runtime env template:
  - `config/runtime.example.exs`
- Integration instructions:
- `README.md`

How to use quickly:

1. Create a new Phoenix app (`mix phx.new food_wheel --live`) or open your existing Phoenix app.
2. Merge router snippets into `lib/food_wheel_web/router.ex`.
3. Add runtime env values from `config/runtime.example.exs`.
4. Run migrations and start the server.
