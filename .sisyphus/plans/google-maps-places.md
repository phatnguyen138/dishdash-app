# Replace Gemini Restaurant Search with Google Maps Places API

## TL;DR

> **Quick Summary**: Replace the slow Gemini API call (~25s) for restaurant suggestions with Google Maps Places API (~1-2s) for instant results when spinning the wheel.
> 
> **Deliverables**:
> - New `FoodWheel.Places` module (Google Maps Places API client)
> - Updated `FoodWheel.AI` to use Places API for restaurant search
> - Config + env var for `GOOGLE_PLACES_API_KEY`
> - Gemini retained for chat suggestions only
> 
> **Estimated Effort**: Short
> **Parallel Execution**: YES - 2 waves
> **Critical Path**: Task 1 → Task 3 → Task 4

---

## Context

### Original Request
Replace the slow Gemini API restaurant search with Google Maps Places API for faster response times. The search should be food-specific (e.g., spinning "Phở Bò" should find phở restaurants nearby).

### Interview Summary
- **API Choice**: Google Maps Places API v1 Text Search - food-specific queries like "quán phở bò near [lat],[lng]"
- **Scope**: Restaurant search only - keep Gemini for chat suggestions
- **API Key**: User needs setup guidance for Google Cloud Console

### Research Findings
- Current `GeminiClient.restaurants_for_food/3` takes ~25 seconds per call
- LiveView already uses async `Task.start` + `send` pattern for AI calls
- Return type: `[%{name: String.t(), url: String.t() | nil, address: String.t() | nil}]`
- Finch HTTP client already in deps
- Places API v1 Text Search: `POST https://places.googleapis.com/v1/places:searchText`

---

## Work Objectives

### Core Objective
Replace `GeminiClient.restaurants_for_food/3` with a Google Maps Places API call that returns the same data format in ~1-2 seconds instead of ~25 seconds.

### Concrete Deliverables
- `lib/food_wheel/places.ex` — new module calling Google Maps Places API
- Updated `lib/food_wheel/ai.ex` — delegates to Places for restaurant search
- Updated `config/runtime.exs` — new `:google_places` config block
- Updated `.env.example` — `GOOGLE_PLACES_API_KEY` placeholder

### Definition of Done
- [ ] `mix compile` passes with zero errors
- [ ] Wheel spin returns restaurant suggestions in <3 seconds
- [ ] Restaurant data format unchanged: `%{name, url, address}`
- [ ] Chat suggestions still use Gemini (unaffected)

### Must Have
- Food-specific search: "Phở Bò" → search for phở restaurants, not generic restaurants
- Same return format as current Gemini client
- Error handling with fallback to empty list
- API key read from environment variable

### Must NOT Have (Guardrails)
- Do NOT modify `GeminiClient` for chat suggestions — that stays on Gemini
- Do NOT change the LiveView async pattern (`Task.start` + `send`)
- Do NOT add new dependencies — use Finch (already in deps)
- Do NOT change the wheel spin UI or result modal

---

## Verification Strategy

### Test Decision
- **Infrastructure exists**: YES (mix test)
- **Automated tests**: Tests after
- **Framework**: ExUnit

### QA Policy
Every task includes agent-executed QA scenarios.

---

## Execution Strategy

### Parallel Execution Waves

```
Wave 1 (Start Immediately):
├── Task 1: Add Google Places config + API key setup guide [quick]
├── Task 2: Create FoodWheel.Places module [unspecified-high]

Wave 2 (After Wave 1):
├── Task 3: Update FoodWheel.AI to delegate to Places [quick]
├── Task 4: Add unit tests for Places module [quick]

Wave FINAL:
├── Task F1: Verify end-to-end flow [quick]
```

### Dependency Matrix
- **Task 1**: — → Task 2 (config needed before Places module)
- **Task 2**: Task 1 → Task 3 (Places module must exist before AI delegates to it)
- **Task 3**: Task 2 → Task F1 (integration point)
- **Task 4**: Task 2 → — (can run in parallel with Task 3)

---

## TODOs

- [ ] 1. Add Google Places API config and setup guide

  **What to do**:
  - Add `config :food_wheel, :google_places, api_key: System.get_env("GOOGLE_PLACES_API_KEY")` to `config/runtime.exs`
  - Add `GOOGLE_PLACES_API_KEY=your_key_here` to `.env.example`
  - Document in comments which Google Cloud APIs to enable: "Places API (New)"

  **Must NOT do**:
  - Do not modify existing Google OAuth config

  **Recommended Agent Profile**:
  - **Category**: `quick`
  - **Skills**: []

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Task 2)
  - **Blocks**: Task 2, Task 3
  - **Blocked By**: None

  **References**:
  - `config/runtime.exs:27-32` — existing Ueberauth/Google config pattern to follow
  - `.env.example` — existing env var format

  **Acceptance Criteria**:
  - [ ] `config/runtime.exs` has `:google_places` config block
  - [ ] `.env.example` has `GOOGLE_PLACES_API_KEY` placeholder

  **QA Scenarios**:

  ```
  Scenario: Config loads without error
    Tool: Bash
    Steps:
      1. Run `mix compile` from project root
      2. Verify exit code 0
    Expected Result: Clean compile, no warnings about missing config
    Evidence: .sisyphus/evidence/task-1-config-compile.txt
  ```

  **Commit**: YES (groups with Task 2)
  - Message: `feat(places): add Google Maps Places API config`
  - Files: `config/runtime.exs`, `.env.example`

---

- [ ] 2. Create FoodWheel.Places module

  **What to do**:
  - Create `lib/food_wheel/places.ex` with a `search_restaurants/3` function
  - Use `searchText` endpoint: `POST https://places.googleapis.com/v1/places:searchText`
  - Query format: `"quán {food_name} near {lat},{lng}"` for food-specific results
  - Parse response: extract `displayName.text`, `formattedAddress`, `id` from each place
  - Build Google Maps URL from place ID: `"https://maps.google.com/?cid={id}"` or use `googleMapsUri` if returned
  - Return `{:ok, [%{name: String.t(), url: String.t() | nil, address: String.t() | nil}]}` matching existing type
  - Use `Finch.build(:post, url, headers, body) |> Finch.request(FoodWheel.Finch)` for HTTP (Finch already in deps)
  - Handle errors: `{:error, reason}` for HTTP failures, empty list for no results
  - Read API key from `Application.get_env(:food_wheel, :google_places)[:api_key]`

  **Must NOT do**:
  - Do not add new dependencies
  - Do not modify GeminiClient

  **Recommended Agent Profile**:
  - **Category**: `unspecified-high`
  - **Skills**: []

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Task 1)
  - **Blocks**: Task 3, Task 4
  - **Blocked By**: Task 1 (needs config)

  **References**:
  - `lib/food_wheel/ai/gemini_client.ex:12-25` — current `restaurants_for_food/3` function signature and return type to match
  - `lib/food_wheel/ai.ex:4` — `@type suggestion :: %{name: String.t(), url: String.t() | nil, address: String.t() | nil}`
  - `lib/food_wheel/ai/gemini_client.ex:242-252` — pattern for reading config from Application env
  - Finch docs: `https://hexdocs.pm/finch/` — HTTP client usage

  **Acceptance Criteria**:
  - [ ] `lib/food_wheel/places.ex` exists with `search_restaurants/3` function
  - [ ] Function signature: `search_restaurants(food_name :: String.t(), lat :: float(), lng :: float()) :: {:ok, [suggestion()]} | {:error, term()}`
  - [ ] Uses Places API v1 Text Search endpoint
  - [ ] Returns same data format as GeminiClient

  **QA Scenarios**:

  ```
  Scenario: Module compiles and function is callable
    Tool: Bash
    Steps:
      1. Run `mix compile` from project root
      2. Run `mix run -e "IO.inspect(FoodWheel.Places.search_restaurants(\"Phở Bò\", 10.7769, 106.7009))"`
      3. Verify output shows {:ok, [%{name: _, url: _, address: _}]} or {:error, _}
    Expected Result: Function returns valid data structure
    Evidence: .sisyphus/evidence/task-2-places-call.txt

  Scenario: Error handling for missing API key
    Tool: Bash
    Steps:
      1. Run `mix run -e "Application.put_env(:food_wheel, :google_places, api_key: nil); IO.inspect(FoodWheel.Places.search_restaurants(\"Phở\", 10.7769, 106.7009))"`
      2. Verify returns {:error, _} not crash
    Expected Result: Graceful error, no exception
    Evidence: .sisyphus/evidence/task-2-places-no-key.txt
  ```

  **Commit**: YES (groups with Task 1)
  - Message: `feat(places): add Google Maps Places API client`
  - Files: `lib/food_wheel/places.ex`

---

- [ ] 3. Update FoodWheel.AI to use Places for restaurant search

  **What to do**:
  - In `lib/food_wheel/ai.ex`, change `restaurants_for_spin_result/2` to call `Places.search_restaurants/3` instead of `GeminiClient.restaurants_for_food/3`
  - Keep `suggestions_for_chat/4` unchanged (still uses Gemini)
  - Remove or keep `GeminiClient.restaurants_for_food/3` as dead code (up to implementer)

  **Must NOT do**:
  - Do not change `suggestions_for_chat` — it stays on Gemini
  - Do not change the function signature of `restaurants_for_spin_result/2`

  **Recommended Agent Profile**:
  - **Category**: `quick`
  - **Skills**: []

  **Parallelization**:
  - **Can Run In Parallel**: NO
  - **Parallel Group**: Wave 2
  - **Blocks**: Task F1
  - **Blocked By**: Task 2

  **References**:
  - `lib/food_wheel/ai.ex:6-10` — current `restaurants_for_spin_result/2` to modify
  - `lib/food_wheel/places.ex` — new module created in Task 2

  **Acceptance Criteria**:
  - [ ] `restaurants_for_spin_result/2` calls `Places.search_restaurants/3`
  - [ ] `suggestions_for_chat/4` still calls `GeminiClient.chat_suggestions/4`
  - [ ] Function signature unchanged

  **QA Scenarios**:

  ```
  Scenario: AI module delegates to Places
    Tool: Bash
    Steps:
      1. Run `mix compile`
      2. Run `mix run -e "IO.inspect(FoodWheel.AI.restaurants_for_spin_result(\"Phở Bò\", %{lat: 10.7769, lng: 106.7009}))"`
      3. Verify returns {:ok, [%{name: _, url: _, address: _}]}
    Expected Result: Works via Places API, not Gemini
    Evidence: .sisyphus/evidence/task-3-ai-delegates.txt

  Scenario: Chat suggestions still use Gemini
    Tool: Bash
    Steps:
      1. Run `mix run -e "IO.inspect(function_exported?(FoodWheel.AI, :suggestions_for_chat, 4))"`
      2. Verify returns true
    Expected Result: Chat function still exists and uses Gemini
    Evidence: .sisyphus/evidence/task-3-chat-gemini.txt
  ```

  **Commit**: YES
  - Message: `refactor(ai): delegate restaurant search to Google Maps Places API`
  - Files: `lib/food_wheel/ai.ex`

---

- [ ] 4. Add unit tests for Places module

  **What to do**:
  - Create `test/food_wheel/places_test.exs`
  - Test `search_restaurants/3` with mocked HTTP response
  - Test error cases: HTTP failure, missing API key, empty results
  - Use Mox or bypass for HTTP mocking (check if project has any mocking setup)

  **Must NOT do**:
  - Do not make real API calls in tests

  **Recommended Agent Profile**:
  - **Category**: `quick`
  - **Skills**: []

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 2 (with Task 3)
  - **Blocks**: Task F1
  - **Blocked By**: Task 2

  **References**:
  - `test/test_helper.exs` — test setup
  - `lib/food_wheel/places.ex` — module to test

  **Acceptance Criteria**:
  - [ ] `test/food_wheel/places_test.exs` exists
  - [ ] Tests cover success, HTTP error, and empty results
  - [ ] `mix test` passes

  **QA Scenarios**:

  ```
  Scenario: Tests pass
    Tool: Bash
    Steps:
      1. Run `mix test test/food_wheel/places_test.exs`
      2. Verify exit code 0
    Expected Result: All tests pass
    Evidence: .sisyphus/evidence/task-4-tests.txt
  ```

  **Commit**: YES
  - Message: `test(places): add unit tests for Places API client`
  - Files: `test/food_wheel/places_test.exs`

---

## Final Verification Wave

- [ ] F1. **End-to-end verification** — `quick`
  Start the Phoenix server, spin the wheel, verify restaurant suggestions appear in <3 seconds with correct data format.

---

## Commit Strategy

- **Tasks 1+2**: `feat(places): add Google Maps Places API client and config`
- **Task 3**: `refactor(ai): delegate restaurant search to Google Maps Places API`
- **Task 4**: `test(places): add unit tests for Places API client`

---

## Success Criteria

### Verification Commands
```bash
mix compile                                    # Expected: clean compile
mix test                                       # Expected: all pass
mix run -e "IO.inspect(FoodWheel.AI.restaurants_for_spin_result(\"Phở Bò\", %{lat: 10.7769, lng: 106.7009}))"  # Expected: {:ok, [%{name: _, url: _, address: _}]}
```

### Final Checklist
- [ ] Restaurant search returns in <3 seconds (vs ~25s with Gemini)
- [ ] Food-specific results (phở query returns phở restaurants)
- [ ] Same data format: `%{name, url, address}`
- [ ] Chat suggestions still use Gemini
- [ ] No new dependencies added

---

## API Key Setup Guide (for user)

1. Go to [Google Cloud Console](https://console.cloud.google.com/)
2. Create/select a project
3. Enable **Places API (New)** in APIs & Services
4. Go to **Credentials** → Create API Key
5. Restrict key to **Places API** only
6. Add `GOOGLE_PLACES_API_KEY=<your_key>` to `.env`
7. Restart Phoenix server
