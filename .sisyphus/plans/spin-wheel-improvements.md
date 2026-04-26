# Spin Wheel Improvements — Location, Debug Cleanup, Map Links

## TL;DR

> **Quick Summary**: Fix 3 issues in the food wheel: (1) add browser geolocation so restaurant search uses real user location instead of hardcoded HCM coords, (2) remove debug info ("extra=244, idx=2") leaking into the result modal, (3) fix inaccurate Google Maps links by including restaurant name instead of coordinates-only search.
>
> **Deliverables**:
> - Geolocation JS hook + shared `on_mount` callback for LiveViews
> - Clean result modal (no debug info)
> - Accurate Google Maps search URLs with restaurant name
> - Updated tests for new URL format
>
> **Estimated Effort**: Medium
> **Parallel Execution**: YES - 3 waves
> **Critical Path**: Task 3 → Task 5 → Task 6

---

## Context

### Original Request
Three issues with the spin wheel: (1) location is hardcoded — should prompt user for location, (2) debug info "extra=244, idx=2" shows in result modal, (3) Google Maps links don't go to the exact restaurant.

### Interview Summary
**Key Discussions**:
- Location method: Browser Geolocation API with HCM center fallback (user chose this over dropdown)
- Map links: Use improved Google Maps search format with restaurant name (user chose this over Goong Maps or dual links)
- Scope: Both wheel page AND chat suggestions page need location fix

**Research Findings**:
- `wheel_live.ex:29` hardcodes `%{lat: 10.7769, lng: 106.7009}` (District 1, HCMC)
- `chats_live.ex:25` hardcodes the same coords
- `wheel_live.ex:277-279` has an explicit debug `<p>` rendering `extra=` and `idx=`
- `places.ex:148` builds `https://www.google.com/maps?q=#{lat},#{lng}` — coordinate-only search
- TWO separate URL paths exist: Places (our code) and Gemini (AI-generated responses we don't control)
- Chat `suggestion_location` is a separate text field for Gemini prompts, not just coords
- `places_test.exs:66,71` asserts the old `?q=` URL format
- `FoodWheelWeb.live_view` macro (no `on_mount`) is the natural place for shared geolocation
- User schema has `lat`/`lng` fields but they're never populated from browser

### Metis Review
**Identified Gaps** (addressed):
- Two URL construction paths: Fixed only the Places path (our code). Gemini-sourced URLs are out of scope (we don't control AI responses).
- Chat `suggestion_location` is a separate text field: Acknowledged. Geolocation updates `coords` assign; `suggestion_location` stays as manual text input.
- `send_map_message` stores URLs in DB: Both old and new formats work on Google Maps. No migration needed.
- Goong API receives invalid coords if geolocation fails: HCM fallback ensures coords are always valid floats. No additional guard needed.
- No LiveView integration tests exist: Out of scope for this task.
- Race condition (user clicks GO before geolocation resolves): Acceptable UX — fallback coords work.

---

## Work Objectives

### Core Objective
Fix three spin wheel issues: hardcoded location, debug info leak, and inaccurate map links — making restaurant search location-aware and map links direct users to actual restaurants.

### Concrete Deliverables
- Shared geolocation `on_mount` callback in `FoodWheelWeb.live_view` macro
- `Geolocation` JS hook in `assets/js/app.js`
- `phx-hook="Geolocation"` div elements in both `wheel_live.ex` and `chats_live.ex` templates
- `handle_event("geolocation", ...)` in both LiveViews to update `:coords` assign
- Removed debug paragraph at `wheel_live.ex:277-279`
- Updated URL construction in `places.ex:146-151` to include restaurant name
- Updated test assertions in `places_test.exs:66,71`

### Definition of Done
- [ ] `grep -n "extra=" lib/food_wheel_web/live/wheel_live.ex` returns no matches in template section
- [ ] `mix test test/food_wheel/places_test.exs` passes
- [ ] Browser geolocation pushes coords to both `/` and `/chats` LiveViews
- [ ] Geolocation denial falls back to HCM center silently (no crash, no alert)
- [ ] Restaurant "Maps" links use `/search/{name}/@{lat},{lng}` format with URL-encoded Vietnamese names

### Must Have
- Browser Geolocation API hook pushing real coordinates to LiveView socket
- Debug info paragraph removed from result modal
- Google Maps URLs include restaurant name for accuracy
- Vietnamese restaurant names properly URL-encoded
- HCM center fallback when geolocation is denied/unavailable
- Both wheel and chat pages receive geolocation updates

### Must NOT Have (Guardrails)
- Do NOT update User `lat`/`lng` fields in the database from browser geolocation (out of scope)
- Do NOT change Gemini/AI suggestion URL flow — those URLs come from AI responses (out of scope)
- Do NOT modify `find_nearby_candidates/3` to use geographic proximity (out of scope)
- Do NOT add geolocation UI indicators, loading spinners, or "detecting location..." states
- Do NOT add LiveView integration tests (none exist, out of scope)
- Do NOT add a city/district dropdown (user chose browser geolocation only)
- Do NOT replace debug `<p>` with something else — remove it completely
- Do NOT add validation guards to Goong autocomplete coords (HCM fallback ensures valid floats)

---

## Verification Strategy (MANDATORY)

> **ZERO HUMAN INTERVENTION** — ALL verification is agent-executed. No exceptions.
> Acceptance criteria requiring "user manually tests/confirms" are FORBIDDEN.

### Test Decision
- **Infrastructure exists**: YES (`mix test`, ExUnit, `meck` for mocking)
- **Automated tests**: YES (tests-after — update existing test to match new URL format)
- **Framework**: ExUnit + meck (existing)
- **If TDD**: N/A — updating existing test, not creating new test infrastructure

### QA Policy
Every task MUST include agent-executed QA scenarios (see TODO template below).
Evidence saved to `.sisyphus/evidence/task-{N}-{scenario-slug}.{ext}`.

- **Frontend/UI**: Use Playwright (playwright skill) — Navigate, interact, assert DOM, screenshot
- **API/Backend**: Use Bash (curl) — Send requests, assert status + response

---

## Execution Strategy

### Parallel Execution Waves

```
Wave 1 (Start Immediately — independent fixes):
├── Task 1: Remove debug info from result modal [quick]
├── Task 2: Fix Google Maps URL format in Places module [quick]
└── Task 3: Create Geolocation JS hook [quick]

Wave 2 (After Wave 1 — shared infrastructure):
├── Task 4: Update Places test for new URL format [quick]
└── Task 5: Add shared geolocation on_mount callback [unspecified-high]

Wave 3 (After Wave 2 — LiveView integration):
├── Task 6: Wire geolocation into WheelLive [unspecified-high]
└── Task 7: Wire geolocation into ChatsLive [quick]

Wave FINAL (After ALL tasks — 4 parallel reviews):
├── Task F1: Plan compliance audit (oracle)
├── Task F2: Code quality review (unspecified-high)
├── Task F3: Real manual QA (unspecified-high + playwright)
└── Task F4: Scope fidelity check (deep)
→ Present results → Get explicit user okay

Critical Path: Task 3 → Task 5 → Task 6
Parallel Speedup: ~60% faster than sequential
Max Concurrent: 3 (Wave 1)
```

### Dependency Matrix

| Task | Depends On | Blocks |
|------|-----------|--------|
| 1 | - | 4 (indirect) |
| 2 | - | 4 |
| 3 | - | 5 |
| 4 | 2 | - |
| 5 | 3 | 6, 7 |
| 6 | 5 | - |
| 7 | 5 | - |
| F1-F4 | 1-7 | - |

### Agent Dispatch Summary

- **Wave 1**: 3 agents — T1 → `quick`, T2 → `quick`, T3 → `quick`
- **Wave 2**: 2 agents — T4 → `quick`, T5 → `unspecified-high`
- **Wave 3**: 2 agents — T6 → `unspecified-high`, T7 → `quick`
- **FINAL**: 4 agents — F1 → `oracle`, F2 → `unspecified-high`, F3 → `unspecified-high` (+playwright), F4 → `deep`

---

## TODOs

- [x] 1. Remove debug info from result modal

  **What to do**:
  - In `lib/food_wheel_web/live/wheel_live.ex`, delete lines 277-279 (the `<p>` element rendering `extra=<%= @last_extra_degrees %>, idx=<%= FoodWheel.Wheel.winning_index(@last_extra_degrees || 0) %>`)
  - Do NOT replace it with anything — remove the entire `<p>` block
  - The `@last_extra_degrees` assign is still used internally for spin animation rotation (`rotation` assign), so do NOT remove the assign itself from `handle_event("spin", ...)`

  **Must NOT do**:
  - Do NOT remove `@last_extra_degrees` assign from the socket — it's still needed for spin animation
  - Do NOT replace the debug line with a different debug line or comment
  - Do NOT remove `@spin_token` or any other assigns

  **Recommended Agent Profile**:
  - **Category**: `quick`
    - Reason: Single 3-line deletion, no logic changes, no dependencies
  - **Skills**: []

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Tasks 2, 3)
  - **Blocks**: None (independent fix)
  - **Blocked By**: None

  **References**:

  **Pattern References**:
  - `lib/food_wheel_web/live/wheel_live.ex:269-321` — Result modal section where the debug `<p>` lives (lines 277-279)
  - `lib/food_wheel_web/live/wheel_live.ex:51-119` — `handle_event("spin", ...)` where `@last_extra_degrees` is assigned (DO NOT touch)

  **Why Each Reference Matters**:
  - The result modal section (lines 269-321) is where the debug `<p>` must be removed. The `@last_extra_degrees` assign is used on line 107 for rotation calculation — it MUST stay even after removing the debug display.

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY)**:

  ```
  Scenario: Debug info is removed from result modal
    Tool: Bash (grep)
    Preconditions: File is saved after edit
    Steps:
      1. grep -n "extra=" lib/food_wheel_web/live/wheel_live.ex
      2. Assert: no lines in the template (render function) contain "extra="
      3. grep -n "winning_index" lib/food_wheel_web/live/wheel_live.ex
      4. Assert: only the assign line (~line 56 calling Wheel.winner) appears, no template rendering
    Expected Result: No debug info rendered in UI template
    Failure Indicators: Any line in the ~H sigil containing "extra=" or "winning_index"
    Evidence: .sisyphus/evidence/task-1-debug-removed.txt

  Scenario: Spin animation still works (assign preserved)
    Tool: Bash (grep)
    Preconditions: Edit complete
    Steps:
      1. grep -n "last_extra_degrees" lib/food_wheel_web/live/wheel_live.ex
      2. Assert: line ~107 still has `assign(:last_extra_degrees, extra_degrees)`
      3. Assert: line ~98 still has `new_rotation = new_spin_count * 1800 + extra_degrees`
    Expected Result: `@last_extra_degrees` is still assigned but not rendered in template
    Failure Indicators: `last_extra_degrees` completely removed from file
    Evidence: .sisyphus/evidence/task-1-assign-preserved.txt
  ```

  **Commit**: YES (groups with Task 1 only)
  - Message: `fix(wheel): remove debug info from result modal`
  - Files: `lib/food_wheel_web/live/wheel_live.ex`

- [x] 2. Fix Google Maps URL format in Places module

  **What to do**:
  - In `lib/food_wheel/places.ex`, change line 148 from:
    ```elixir
    "https://www.google.com/maps?q=#{lat},#{lng}"
    ```
    to:
    ```elixir
    "https://www.google.com/maps/search/#{URI.encode_www_form(name || "")}/@#{lat},#{lng}"
    ```
  - This changes the Google Maps URL from a coordinate-only search (`?q=lat,lng`) to a place name search near coordinates (`/search/name/@lat,lng`), which directs users to the actual restaurant
  - The `name` variable is already available in `parse_detail/1` (extracted at line 140: `name = result["name"]`)
  - Vietnamese characters like "Bún Chả Hương Liên" will be properly URL-encoded by `URI.encode_www_form/1`

  **Must NOT do**:
  - Do NOT modify the Gemini client URL flow (`lib/food_wheel/ai/gemini_client.ex`) — those URLs come from AI responses
  - Do NOT change the Goong API query format or autocomplete logic
  - Do NOT add `place_id` to the suggestion type (out of scope)

  **Recommended Agent Profile**:
  - **Category**: `quick`
    - Reason: Single line change in one function, well-defined scope
  - **Skills**: []

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Tasks 1, 3)
  - **Blocks**: Task 4 (test update depends on this)
  - **Blocked By**: None

  **References**:

  **Pattern References**:
  - `lib/food_wheel/places.ex:139-158` — `parse_detail/1` function where URL is constructed. Line 140 extracts `name`, line 148 builds URL with only lat/lng.
  - `test/food_wheel/places_test.exs:66` — Asserts `first.url == "https://www.google.com/maps?q=10.7769,106.7009"` (must update to new format)
  - `test/food_wheel/places_test.exs:71` — Asserts `second.url == "https://www.google.com/maps?q=10.8,106.7"` (must update to new format)

  **API/Type References**:
  - `lib/food_wheel/places.ex:10` — `@type suggestion :: %{name: String.t(), url: String.t() | nil, address: String.t() | nil}` — the suggestion type stays the same, URL format changes

  **Why Each Reference Matters**:
  - `parse_detail/1` is the only place where Google Maps URLs are constructed for the Places path. The `name` variable is already in scope, making this a one-line change. The test assertions must match the new format.

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY)**:

  ```
  Scenario: URL format includes restaurant name
    Tool: Bash
    Preconditions: Edit complete
    Steps:
      1. grep -n "maps/search" lib/food_wheel/places.ex
      2. Assert: line contains "URI.encode_www_form(name" in the URL construction
      3. grep -n "maps?q=" lib/food_wheel/places.ex
      4. Assert: no lines found (old format removed)
    Expected Result: URL format is /search/{name}/@{lat},{lng} with URI encoding
    Failure Indicators: Old ?q= format still present, or name not URI-encoded
    Evidence: .sisyphus/evidence/task-2-url-format.txt

  Scenario: Vietnamese names are URL-encoded correctly
    Tool: Bash (iex)
    Preconditions: Edit complete
    Steps:
      1. Start iex -S mix
      2. Run: URI.encode_www_form("Bún Chả Hương Liên")
      3. Assert: Result contains percent-encoded characters (%C3%BAn, %E1%BA%A3, etc.)
    Expected Result: Vietnamese characters are properly encoded
    Failure Indicators: Unencoded Vietnamese characters in URL
    Evidence: .sisyphus/evidence/task-2-uri-encoding.txt
  ```

  **Commit**: YES (groups with Task 4)
  - Message: `fix(places): use search format for Google Maps URLs with restaurant name`
  - Files: `lib/food_wheel/places.ex`

- [x] 3. Create Geolocation JS hook

  **What to do**:
  - In `assets/js/app.js`, add a `Geolocation` hook that:
    1. On `mounted()`, calls `navigator.geolocation.getCurrentPosition()` with `enableHighAccuracy: true, timeout: 10000`
    2. On success, pushes `"geolocation"` event via `this.pushEvent("geolocation", {lat: position.coords.latitude, lng: position.coords.longitude})`
    3. On error (any of the 3 error types: permission denied, position unavailable, timeout), does NOTHING — silently falls back to HCM center default coords already in the socket assigns
    4. Does NOT show any UI indicator, alert, or "detecting location..." state
  - Create a `Hooks` object containing the `Geolocation` hook, then pass `{hooks: Hooks}` to the `LiveSocket` constructor
  - The current `app.js` is minimal (11 lines). Add the hook definition before the LiveSocket construction.
  - Use `phx-hook="Geolocation"` pattern — the hook requires a DOM element with an `id` attribute to attach to

  **Must NOT do**:
  - Do NOT add a "detecting location..." loading state
  - Do NOT show an alert or notification when geolocation is denied
  - Do NOT add a fallback server push — the HCM center `assign(:coords, ...)` in mount already serves as fallback
  - Do NOT modify the existing esbuild or Tailwind config

  **Recommended Agent Profile**:
  - **Category**: `quick`
    - Reason: Small JS addition (~20 lines), well-defined scope, no dependencies on other tasks
  - **Skills**: []

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Tasks 1, 2)
  - **Blocks**: Task 5 (on_mount callback needs this hook name)
  - **Blocked By**: None

  **References**:

  **Pattern References**:
  - `assets/js/app.js` — Current file (11 lines). Need to add Hooks object and Geolocation hook before LiveSocket construction.
  - Phoenix LiveView hooks documentation: `mounted()` callback fires when element connects, `this.pushEvent()` sends event to LiveView

  **API/Type References**:
  - MDN `Geolocation.getCurrentPosition()` API: success callback receives `GeolocationPosition` with `coords.latitude` and `coords.longitude`
  - Error codes: `1` (permission denied), `2` (position unavailable), `3` (timeout)

  **Why Each Reference Matters**:
  - `app.js` is where the LiveSocket is initialized. The Hooks object must be created and passed to LiveSocket before connection. The `mounted()` callback is the right lifecycle hook because it fires after DOM connection.

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY)**:

  ```
  Scenario: Geolocation hook pushes coordinates on success
    Tool: Playwright
    Preconditions: Phoenix server running, browser allows geolocation
    Steps:
      1. Navigate to http://localhost:4000/
      2. Open browser DevTools → Network → WS (WebSocket frames)
      3. Look for a "geolocation" event in the WebSocket frames
      4. Assert: event payload contains "lat" and "lng" keys with float values
    Expected Result: Geolocation event pushed to LiveView with real coordinates
    Failure Indicators: No "geolocation" event in WebSocket frames
    Evidence: .sisyphus/evidence/task-3-geolocation-success.png

  Scenario: Geolocation denied falls back silently
    Tool: Playwright
    Preconditions: Phoenix server running, browser denies geolocation
    Steps:
      1. Configure Playwright context to deny geolocation permission
      2. Navigate to http://localhost:4000/
      3. Assert: page loads normally, no JavaScript errors in console
      4. Assert: no alert/flash/notification shown to user
    Expected Result: Page loads normally with default HCM coords, no error visible
    Failure Indicators: JavaScript error in console, or alert/flash shown to user
    Evidence: .sisyphus/evidence/task-3-geolocation-denied.png
  ```

  **Commit**: YES (groups with Tasks 5, 6, 7)
  - Message: `feat(geolocation): add browser geolocation hook for wheel and chat pages`
  - Files: `assets/js/app.js`

- [x] 4. Update Places test for new URL format

  **What to do**:
  - In `test/food_wheel/places_test.exs`, update the URL assertions:
    - Line 66: Change `"https://www.google.com/maps?q=10.7769,106.7009"` to `"https://www.google.com/maps/search/B%C3%BAn%20Ch%E1%BA%A3%20H%C6%B0%C6%A1ng%20Li%C3%AAn/@10.7769,106.7009"` (the URL-encoded version of "Bún Chả Hương Liên")
    - Line 71: Change `"https://www.google.com/maps?q=10.8,106.7"` to `"https://www.google.com/maps/search/Ph%E1%BB%9F%20L%C3%B2/@10.8,106.7"` (the URL-encoded version of "Phở Lò")
  - Verify the name values come from the mock data in the same test file (lines 26-38):
    - `"Bún Chả Hương Liên"` → `URI.encode_www_form("Bún Chả Hương Liên")` = `"B%C3%BAn%20Ch%E1%BA%A3%20H%C6%B0%C6%A1ng%20Li%C3%AAn"`
    - `"Phở Lò"` → `URI.encode_www_form("Phở Lò")` = `"Ph%E1%BB%9F%20L%C3%B2"`

  **Must NOT do**:
  - Do NOT change the mock data names in the test
  - Do NOT change the test structure or assertion style

  **Recommended Agent Profile**:
  - **Category**: `quick`
    - Reason: Two line changes in a test file, mechanical format update
  - **Skills**: []

  **Parallelization**:
  - **Can Run In Parallel**: NO — depends on Task 2
  - **Parallel Group**: Sequential (after Task 2)
  - **Blocks**: None
  - **Blocked By**: Task 2

  **References**:

  **Test References**:
  - `test/food_wheel/places_test.exs:64-72` — URL assertions that must match new format
  - `test/food_wheel/places_test.exs:26-41` — Mock data with restaurant names used in assertions

  **Why Each Reference Matters**:
  - The test assertions must exactly match what `parse_detail/1` now produces. The mock data provides the `name` values that get URL-encoded into the URL.

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY)**:

  ```
  Scenario: Places tests pass with new URL format
    Tool: Bash
    Preconditions: Task 2 completed
    Steps:
      1. mix test test/food_wheel/places_test.exs
      2. Assert: all tests pass (0 failures)
    Expected Result: All Places tests pass
    Failure Indicators: Any test failure, especially URL format mismatches
    Evidence: .sisyphus/evidence/task-4-test-results.txt
  ```

  **Commit**: YES (groups with Task 2)
  - Message: `fix(places): use search format for Google Maps URLs with restaurant name`
  - Files: `lib/food_wheel/places.ex`, `test/food_wheel/places_test.exs`

- [x] 5. Add shared geolocation on_mount callback

  **What to do**:
  - Create a new module `lib/food_wheel_web/live/geolocation.ex` with an `on_mount` callback:
    1. Define `FoodWheelWeb.Geolocation` module
    2. Implement `on_mount(:geolocation, _params, _session, socket)` that:
       - Checks if `:coords` is already assigned (skip if present to avoid overwriting user's coords)
       - If not assigned, assigns default HCM center coords: `%{lat: 10.7769, lng: 106.7009}`
  - Add `on_mount FoodWheelWeb.Geolocation` to the `live_view` macro in `lib/food_wheel_web.ex` (inside the `quote do` block, after `use Phoenix.LiveView`):
    ```elixir
    on_mount FoodWheelWeb.Geolocation
    ```
  - Add a `handle_event("geolocation", %{"lat" => lat, "lng" => lng}, socket)` callback in `FoodWheelWeb.Geolocation` that:
    1. Parses lat/lng from string to float
    2. Updates socket `:coords` assign with the parsed values
    3. Returns `{:noreply, socket}`

  **Must NOT do**:
  - Do NOT update User `lat`/`lng` in the database from geolocation (out of scope)
  - Do NOT add geolocation UI indicators or loading states
  - Do NOT modify `find_nearby_candidates/3` to use geographic proximity
  - Do NOT remove the hardcoded `assign(:coords, ...)` from individual LiveViews yet (on_mount provides default, the `handle_event` updates it)

  **Recommended Agent Profile**:
  - **Category**: `unspecified-high`
    - Reason: Involves creating new module, modifying existing macro, careful LiveView lifecycle handling
  - **Skills**: []

  **Parallelization**:
  - **Can Run In Parallel**: NO — depends on Task 3
  - **Parallel Group**: Sequential (after Task 3)
  - **Blocks**: Tasks 6, 7
  - **Blocked By**: Task 3 (hook name must match)

  **References**:

  **Pattern References**:
  - `lib/food_wheel_web.ex:27-34` — `live_view` macro where `on_mount` must be added. Currently has `use Phoenix.LiveView, layout: {FoodWheelWeb.Layouts, :live}` but no `on_mount`.
  - `lib/food_wheel_web/live/wheel_live.ex:11-35` — `mount/3` function showing how `:coords` is currently assigned with default `%{lat: 10.7769, lng: 106.7009}`
  - `lib/food_wheel_web/live/chats_live.ex:25` — Same hardcoded coords pattern

  **API/Type References**:
  - Phoenix LiveView `on_mount/2` callback: `on_mount(name, params, session, socket)` → `{:cont, socket} | {:halt, socket}`
  - The `handle_event/3` in LiveView processes events pushed from client hooks via `this.pushEvent()`

  **Why Each Reference Matters**:
  - The `live_view` macro is the shared entry point for all LiveViews. Adding `on_mount` there ensures wheel and chat pages both inherit geolocation. The current `mount/3` in both LiveViews hardcodes coords — the on_mount provides the default, and the `handle_event` updates it from browser.

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY)**:

  ```
  Scenario: Geolocation on_mount provides default coords
    Tool: Bash (iex)
    Preconditions: Module created, macro updated
    Steps:
      1. Start iex -S mix
      2. Check that FoodWheelWeb.Geolocation module exists: Code.ensure_loaded?(FoodWheelWeb.Geolocation)
      3. Assert: returns true
    Expected Result: Geolocation module is loaded and available
    Failure Indicators: Module not found or compilation error
    Evidence: .sisyphus/evidence/task-5-module-loaded.txt

  Scenario: handle_event updates coords
    Tool: Bash (grep)
    Preconditions: Module created
    Steps:
      1. grep -n "handle_event.*geolocation" lib/food_wheel_web/live/geolocation.ex
      2. Assert: line exists with "geolocation" event handler
      3. grep -n "on_mount" lib/food_wheel_web.ex
      4. Assert: line exists with "FoodWheelWeb.Geolocation"
    Expected Result: on_mount callback registered in macro, handle_event handler exists
    Failure Indicators: Missing event handler or missing on_mount registration
    Evidence: .sisyphus/evidence/task-5-on-mount-registered.txt
  ```

  **Commit**: YES (groups with Tasks 3, 6, 7)
  - Message: `feat(geolocation): add browser geolocation hook for wheel and chat pages`
  - Files: `lib/food_wheel_web/live/geolocation.ex`, `lib/food_wheel_web.ex`

- [x] 6. Wire geolocation into WheelLive

  **What to do**:
  - In `lib/food_wheel_web/live/wheel_live.ex`:
    1. Remove the hardcoded `assign(:coords, %{lat: 10.7769, lng: 106.7009})` from `mount/3` (line 29). The `on_mount` callback from Task 5 now provides default coords.
    2. Add a `<div id="geolocation-hook" phx-hook="Geolocation" class="hidden"></div>` element in the template (inside the main `<div>`, near the top). This gives the JS hook a DOM element to attach to.
    3. The `handle_event("geolocation", ...)` is handled by the shared `on_mount` callback module, so no separate handler needed in WheelLive.

  **Must NOT do**:
  - Do NOT add any geolocation error handling UI (alerts, toasts, banners)
  - Do NOT remove `@coords` usage in `handle_event("spin", ...)` — it still reads coords from the socket assigns
  - Do NOT add a loading spinner for geolocation

  **Recommended Agent Profile**:
  - **Category**: `unspecified-high`
    - Reason: Involves modifying LiveView mount and template, must ensure coord flow still works
  - **Skills**: []

  **Parallelization**:
  - **Can Run In Parallel**: NO — depends on Task 5
  - **Parallel Group**: Wave 3 (with Task 7 after Task 5)
  - **Blocks**: None
  - **Blocked By**: Task 5

  **References**:

  **Pattern References**:
  - `lib/food_wheel_web/live/wheel_live.ex:29` — Hardcoded `assign(:coords, %{lat: 10.7769, lng: 106.7009})` to remove
  - `lib/food_wheel_web/live/wheel_live.ex:58` — `coords = socket.assigns.coords` used in spin handler (keep this)
  - `lib/food_wheel_web/live/wheel_live.ex:65` — `AI.restaurants_for_spin_result(winner.name, coords)` uses coords (keep this)
  - `lib/food_wheel_web/live/wheel_live.ex:186-333` — Template where `phx-hook="Geolocation"` div must be added

  **Why Each Reference Matters**:
  - The hardcoded assign on line 29 must be removed because the on_mount callback now provides default coords. The `coords = socket.assigns.coords` on line 58 is fine — it reads from the assigns that the on_mount/handler populated. The template needs a div element for the JS hook to attach to.

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY)**:

  ```
  Scenario: WheelLive uses dynamic coords from geolocation
    Tool: Playwright
    Preconditions: Phoenix server running
    Steps:
      1. Navigate to http://localhost:4000/
      2. Open DevTools → Console
      3. Assert: no JavaScript errors
      4. Open DevTools → Network → WS frames
      5. Verify "geolocation" event pushed with lat/lng
    Expected Result: Wheel page loads, geolocation event fires, no JS errors
    Failure Indicators: JavaScript error, no geolocation event in WS frames
    Evidence: .sisyphus/evidence/task-6-wheel-geolocation.png

  Scenario: Wheel spin still works after geolocation wiring
    Tool: Playwright
    Preconditions: Wheel page loaded, geolocation received
    Steps:
      1. Click the "GO" button in the center of the wheel
      2. Wait for 4-second spin animation to complete
      3. Assert: result modal appears with winner name
      4. Assert: restaurant suggestions load (may take a few seconds)
    Expected Result: Wheel spin completes, shows result modal with restaurants
    Failure Indicators: Wheel doesn't spin, result modal doesn't appear, no restaurants
    Evidence: .sisyphus/evidence/task-6-wheel-spin.png

  Scenario: Geolocation denied — wheel still works with fallback
    Tool: Playwright
    Preconditions: Browser denies geolocation permission
    Steps:
      1. Configure Playwright context to deny geolocation
      2. Navigate to http://localhost:4000/
      3. Click "GO" button
      4. Assert: wheel spins and shows result modal
    Expected Result: Wheel works with HCM fallback coords
    Failure Indicators: Page crashes, wheel doesn't spin, no restaurants found
    Evidence: .sisyphus/evidence/task-6-wheel-denied.png
  ```

  **Commit**: YES (groups with Tasks 3, 5, 7)
  - Message: `feat(geolocation): add browser geolocation hook for wheel and chat pages`
  - Files: `lib/food_wheel_web/live/wheel_live.ex`

- [x] 7. Wire geolocation into ChatsLive

  **What to do**:
  - In `lib/food_wheel_web/live/chats_live.ex`:
    1. Remove the hardcoded `assign(:coords, %{lat: 10.7769, lng: 106.7009})` from `mount/3` (line 25). The `on_mount` callback from Task 5 now provides default coords.
    2. Add a `<div id="geolocation-hook-chat" phx-hook="Geolocation" class="hidden"></div>` element in the template. Use a different `id` than WheelLive's hook (`geolocation-hook` vs `geolocation-hook-chat`) to avoid DOM conflicts.
    3. The `handle_event("geolocation", ...)` is handled by the shared module from Task 5.

  **Must NOT do**:
  - Do NOT add geolocation UI indicators
  - Do NOT modify `suggestion_location` — it's a separate text field for Gemini prompts
  - Do NOT use the same `id` as WheelLive's geolocation div

  **Recommended Agent Profile**:
  - **Category**: `quick`
    - Reason: Mirror of Task 6 but in a different LiveView, straightforward
  - **Skills**: []

  **Parallelization**:
  - **Can Run In Parallel**: NO — depends on Task 5
  - **Parallel Group**: Wave 3 (with Task 6, parallel since different LiveViews)
  - **Blocks**: None
  - **Blocked By**: Task 5

  **References**:

  **Pattern References**:
  - `lib/food_wheel_web/live/chats_live.ex:25` — Hardcoded `assign(:coords, %{lat: 10.7769, lng: 106.7009})` to remove
  - `lib/food_wheel_web/live/chats_live.ex:90-93` — Uses `socket.assigns.coords` for AI suggestions (keep this)

  **Why Each Reference Matters**:
  - Same pattern as WheelLive but in the chat page. The hardcoded assign must go, replaced by on_mount default. The coords assign is still read from socket assigns in suggestion handlers.

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY)**:

  ```
  Scenario: ChatsLive uses dynamic coords from geolocation
    Tool: Playwright
    Preconditions: Phoenix server running
    Steps:
      1. Navigate to http://localhost:4000/chats
      2. Open DevTools → Console
      3. Assert: no JavaScript errors
      4. Open DevTools → Network → WS frames
      5. Verify "geolocation" event pushed with lat/lng
    Expected Result: Chat page loads, geolocation event fires, no JS errors
    Failure Indicators: JavaScript error, no geolocation event
    Evidence: .sisyphus/evidence/task-7-chats-geolocation.png

  Scenario: Chat suggestions still work after geolocation wiring
    Tool: Playwright
    Preconditions: Chat page loaded
    Steps:
      1. Select a chat room or create a new conversation
      2. Trigger suggestion panel (if applicable)
      3. Assert: suggestions load (or appropriate behavior)
    Expected Result: Chat suggestions work with real or fallback coords
    Failure Indicators: Error loading suggestions, blank suggestion panel
    Evidence: .sisyphus/evidence/task-7-chats-suggestions.png
  ```

  **Commit**: YES (groups with Tasks 3, 5, 6)
  - Message: `feat(geolocation): add browser geolocation hook for wheel and chat pages`
  - Files: `lib/food_wheel_web/live/chats_live.ex`

---

## Final Verification Wave (MANDATORY — after ALL implementation tasks)

> 4 review agents run in PARALLEL. ALL must APPROVE. Present consolidated results to user and get explicit "okay" before completing.
>
> **Do NOT auto-proceed after verification. Wait for user's explicit approval before marking work complete.**
> **Never mark F1-F4 as checked before getting user's okay.** Rejection or user feedback -> fix -> re-run -> present again -> wait for okay.

- [x] F1. **Plan Compliance Audit** — `oracle`
  Read the plan end-to-end. For each "Must Have": verify implementation exists (read file, run command). For each "Must NOT Have": search codebase for forbidden patterns — reject with file:line if found. Check evidence files exist in `.sisyphus/evidence/`. Compare deliverables against plan.
  Output: `Must Have [N/N] | Must NOT Have [N/N] | Tasks [N/N] | VERDICT: APPROVE/REJECT`

- [x] F2. **Code Quality Review** — `unspecified-high`
  Run `mix test` + `mix format --check-formatted`. Review all changed files for: `IO.inspect`, `IO.puts`, commented-out code, unused imports, hardcoded debug values. Check AI slop: excessive comments, over-abstraction, generic names. Verify JavaScript hook is clean and handles all error cases.
  Output: `Tests [N pass/N fail] | Format [PASS/FAIL] | Files [N clean/N issues] | VERDICT`

- [x] F3. **Real Manual QA** — `unspecified-high` (+ `playwright` skill)
  Start from clean state. Execute EVERY QA scenario from EVERY task — follow exact steps, capture evidence. Test cross-task integration: spin wheel with geolocation → verify result modal → click Maps link. Deny geolocation → verify fallback. Open chat → verify geolocation pushes coords. Save to `.sisyphus/evidence/final-qa/`.
  Output: `Scenarios [N/N pass] | Integration [N/N] | Edge Cases [N tested] | VERDICT`

- [x] F4. **Scope Fidelity Check** — `deep`
  For each task: read "What to do", read actual diff (git log/diff). Verify 1:1 — everything in spec was built (no missing), nothing beyond spec was built (no creep). Check "Must NOT do" compliance. Detect cross-task contamination. Flag unaccounted changes.
  Output: `Tasks [N/N compliant] | Contamination [CLEAN/N issues] | Unaccounted [CLEAN/N files] | VERDICT`

---

## Commit Strategy

- **1**: `fix(wheel): remove debug info from result modal` - lib/food_wheel_web/live/wheel_live.ex
- **2+4**: `fix(places): use search format for Google Maps URLs with restaurant name` - lib/food_wheel/places.ex, test/food_wheel/places_test.exs
- **3+5+6+7**: `feat(geolocation): add browser geolocation hook for wheel and chat pages` - assets/js/app.js, lib/food_wheel_web.ex, lib/food_wheel_web/live/wheel_live.ex, lib/food_wheel_web/live/chats_live.ex

---

## Success Criteria

### Verification Commands
```bash
# Debug info removed
grep -n "extra=" lib/food_wheel_web/live/wheel_live.ex  # Should return no template matches

# Tests pass
mix test test/food_wheel/places_test.exs  # Should PASS

# Geolocation hook exists
grep -n "navigator.geolocation" assets/js/app.js  # Should return the hook implementation

# URL format updated
grep -n "maps/search" lib/food_wheel/places.ex  # Should return the new URL format
```

### Final Checklist
- [ ] All "Must Have" present
- [ ] All "Must NOT Have" absent (no User DB lat/lng update, no Gemini URL change, no geolocation UI indicators)
- [ ] All tests pass