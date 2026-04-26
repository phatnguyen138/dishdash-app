# Replace Google Places API with Goong.io API

## TL;DR

> **Quick Summary**: Replace the Google Places API (which doesn't work in Vietnam due to billing issues) with Goong.io API for restaurant search. The `FoodWheel.Places` module will be rewritten to use Goong's two-step API (AutoComplete → Place Detail), while preserving the same `search_restaurants/3` interface contract. Google Maps links will be constructed from coordinates.
>
> **Deliverables**:
> - Rewritten `FoodWheel.Places` module using Goong.io API
> - Updated config and env vars for Goong API key
> - Updated tests for Goong API response format
> - Google Maps links from coordinates
>
> **Estimated Effort**: Short
> **Parallel Execution**: YES - 2 waves
> **Critical Path**: Task 1 → Task 2 → Task F1

---

## Context

### Original Request
Google Places API doesn't work in Vietnam (billing loop for Indian users). User created a Goong.io API key and wants to replace Google Places with Goong.io for restaurant search. After searching, show Google Maps link to the restaurant.

### Interview Summary
- **API Choice**: Goong.io API (Vietnamese mapping service, drop-in replacement for Google Maps)
- **Endpoints**: AutoComplete (search) + Place Detail (full info)
- **Key Requirement**: Show Google Maps link (not Goong Maps link)
- **Constraint**: Goong has no text search — must use AutoComplete + Detail two-step pattern

### Research Findings
- Goong.io API docs: `https://docs.goong.io/rest/place/`
- AutoComplete: `GET https://rsapi.goong.io/Place/AutoComplete?input={query}&api_key={key}&location={lat},{lng}&limit=6`
- Place Detail: `GET https://rsapi.goong.io/Place/Detail?place_id={id}&api_key={key}`
- Response: predictions with `place_id`, `description`, `structured_formatting`
- Place Detail returns: `name`, `formatted_address`, `geometry.location.{lat,lng}`
- Rate limits: 1000/day, 5/second (free tier)
- Requires 7 API calls per search (1 AutoComplete + 6 Detail)

### Metis Review
**Identified Gaps** (addressed):
- Two-step API pattern requires `Task.async_stream` for parallel Detail calls
- Goong cannot filter by place type — results may include non-restaurants
- Error atoms need renaming from `google_places` to `goong`
- Config atom needs renaming from `:google_places` to `:goong`

---

## Work Objectives

### Core Objective
Replace Google Places API with Goong.io API for restaurant search while preserving the `search_restaurants/3` interface contract. Construct Google Maps links from coordinates.

### Concrete Deliverables
- `lib/food_wheel/places.ex` — rewritten to use Goong.io API
- `config/runtime.exs` — updated config atom `:goong`
- `.env.example` — updated env var `GOONG_API_KEY`
- `test/food_wheel/places_test.exs` — updated tests for Goong API format

### Definition of Done
- [ ] `mix compile` passes with zero errors
- [ ] `mix test test/food_wheel/places_test.exs` passes
- [ ] `mix test` passes (no regressions)
- [ ] `search_restaurants/3` returns `{:ok, [%{name: _, url: _, address: _}]}` format
- [ ] Google Maps links are coordinate-based: `https://www.google.com/maps?q={lat},{lng}`

### Must Have
- Goong AutoComplete endpoint for restaurant search
- Goong Place Detail endpoint for full restaurant info
- Google Maps links from coordinates (not Goong Maps links)
- Location bias using user's coordinates
- Parallel Detail calls using `Task.async_stream`
- Error handling for 403 (invalid key), 429 (rate limit), empty results

### Must NOT Have (Guardrails)
- Do NOT change `ai.ex` function signature or return format
- Do NOT change `wheel_live.ex` template or event handlers
- Do NOT touch `chats_live.ex`, `chat.ex`, `message.ex`, or `gemini_client.ex`
- Do NOT add caching layer for Goong results
- Do NOT add client-side filtering by place type
- Do NOT use Goong V2 API (V1 only)
- Do NOT remove dead code in `GeminiClient.restaurants_for_food/3`
- Do NOT add retry/backoff logic for rate limits

---

## Verification Strategy (MANDATORY)

> **ZERO HUMAN INTERVENTION** — ALL verification is agent-executed. No exceptions.

### Test Decision
- **Infrastructure exists**: YES (mix test)
- **Automated tests**: Tests after
- **Framework**: ExUnit
- **Mocking**: meck (already in deps)

### QA Policy
Every task includes agent-executed QA scenarios.

---

## Execution Strategy

### Parallel Execution Waves

```
Wave 1 (Start Immediately — can run in parallel):
├── Task 1: Update config and env vars [quick]
├── Task 2: Rewrite Places module with Goong API [unspecified-high]

Wave 2 (After Wave 1):
├── Task 3: Update tests for Goong API format [quick]

Wave FINAL:
├── Task F1: End-to-end verification [quick]
```

### Dependency Matrix
- **Task 1**: — → Task 2 (config must exist before module)
- **Task 2**: Task 1 → Task 3 (module must exist before tests)
- **Task 3**: Task 2 → Task F1 (tests must pass before verification)

---

## TODOs

- [x] 1. Update config and env vars for Goong API

  **What to do**:
  - Change `config :food_wheel, :google_places` to `config :food_wheel, :goong` in `config/runtime.exs`
  - Change `GOOGLE_PLACES_API_KEY` to `GOONG_API_KEY` in `.env.example`
  - Update comment to reference Goong.io instead of Google Places

  **Must NOT do**:
  - Do not change any other config values
  - Do not modify `ai.ex` or `places.ex` yet

  **Recommended Agent Profile**:
  - **Category**: `quick`
  - **Skills**: []

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Task 2)
  - **Blocks**: Task 2
  - **Blocked By**: None

  **References**:
  - `config/runtime.exs:39-40` — current config block to modify
  - `.env.example:15` — current env var to rename

  **Acceptance Criteria**:
  - [ ] `config/runtime.exs` has `:goong` config atom
  - [ ] `.env.example` has `GOONG_API_KEY` placeholder
  - [ ] No references to `:google_places` or `GOOGLE_PLACES_API_KEY` remain

  **QA Scenarios**:

  ```
  Scenario: Config loads without error
    Tool: Bash
    Steps:
      1. Run `GOONG_API_KEY=test mix compile` from project root
      2. Verify exit code 0
    Expected Result: Clean compile, no warnings about missing config
    Evidence: .sisyphus/evidence/task-1-config-compile.txt
  ```

  **Commit**: YES (groups with Task 2)
  - Message: `feat(goong): replace Google Places config with Goong.io config`
  - Files: `config/runtime.exs`, `.env.example`

---

- [x] 2. Rewrite Places module with Goong.io API

  **What to do**:
  - Rewrite `lib/food_wheel/places.ex` to use Goong.io API
  - Keep `search_restaurants/3` function signature and return type unchanged
  - Use Goong AutoComplete endpoint: `GET https://rsapi.goong.io/Place/AutoComplete`
  - Use Goong Place Detail endpoint: `GET https://rsapi.goong.io/Place/Detail`
  - Implement two-step pattern: AutoComplete → parallel Detail calls
  - Use `Task.async_stream` with `max_concurrency: 3` for parallel Detail calls
  - Construct Google Maps links: `https://www.google.com/maps?q={lat},{lng}`
  - Read API key from `Application.get_env(:food_wheel, :goong)[:api_key]`
  - Use `Finch.build(:get, url)` for HTTP (Finch already in deps)
  - Handle errors: 403 (invalid key), 429 (rate limit), empty results

  **Must NOT do**:
  - Do not add new dependencies
  - Do not change `ai.ex` or `wheel_live.ex`
  - Do not add caching or type filtering

  **Recommended Agent Profile**:
  - **Category**: `unspecified-high`
  - **Skills**: []

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Task 1)
  - **Blocks**: Task 3
  - **Blocked By**: Task 1 (needs config)

  **References**:
  - `lib/food_wheel/places.ex` — current implementation to rewrite
  - Goong AutoComplete docs: `GET https://rsapi.goong.io/Place/AutoComplete?input={query}&api_key={key}&location={lat},{lng}&limit=6`
  - Goong Place Detail docs: `GET https://rsapi.goong.io/Place/Detail?place_id={id}&api_key={key}`
  - Response format: `predictions[].place_id`, `predictions[].description`, `result.name`, `result.formatted_address`, `result.geometry.location.{lat,lng}`

  **Acceptance Criteria**:
  - [ ] `lib/food_wheel/places.ex` exists with Goong API implementation
  - [ ] `search_restaurants/3` signature unchanged: `(String.t(), float(), float()) :: {:ok, [suggestion()]} | {:error, term()}`
  - [ ] Uses Goong AutoComplete + Place Detail endpoints
  - [ ] Uses `Task.async_stream` for parallel Detail calls
  - [ ] Constructs Google Maps links: `https://www.google.com/maps?q={lat},{lng}`
  - [ ] Reads API key from `:goong` config atom

  **QA Scenarios**:

  ```
  Scenario: Module compiles and function is callable
    Tool: Bash
    Steps:
      1. Run `GOONG_API_KEY=test mix compile` from project root
      2. Run `mix run -e "IO.inspect(FoodWheel.Places)"` (with GOONG_API_KEY set)
      3. Verify output shows FoodWheel.Places module info
    Expected Result: Module loads correctly, function is callable
    Evidence: .sisyphus/evidence/task-2-places-call.txt

  Scenario: Error handling for missing API key
    Tool: Bash
    Steps:
      1. Run `GOONG_API_KEY= mix run -e "IO.inspect(FoodWheel.Places.search_restaurants(\"Phở\", 10.7769, 106.7009))"`
      2. Verify returns {:error, :missing_goong_api_key}
    Expected Result: Graceful error, no exception
    Evidence: .sisyphus/evidence/task-2-places-no-key.txt
  ```

  **Commit**: YES (groups with Task 1)
  - Message: `feat(goong): replace Google Places API with Goong.io API`
  - Files: `lib/food_wheel/places.ex`

---

- [x] 3. Update tests for Goong API format

  **What to do**:
  - Rewrite `test/food_wheel/places_test.exs` for Goong API format
  - Update mock responses to match Goong AutoComplete and Place Detail format
  - Update error atom assertions from `:missing_google_places_api_key` to `:missing_goong_api_key`
  - Update URL assertions to match Google Maps coordinate format
  - Test two-step pattern: AutoComplete mock → Detail mock → assembled result
  - Use meck for HTTP mocking (already in deps)

  **Must NOT do**:
  - Do not make real API calls in tests
  - Do not change test file structure

  **Recommended Agent Profile**:
  - **Category**: `quick`
  - **Skills**: []

  **Parallelization**:
  - **Can Run In Parallel**: NO
  - **Parallel Group**: Wave 2
  - **Blocks**: Task F1
  - **Blocked By**: Task 2

  **References**:
  - `test/food_wheel/places_test.exs` — current tests to rewrite
  - Goong AutoComplete response: `{"predictions": [{"place_id": "...", "description": "...", "structured_formatting": {"main_text": "...", "secondary_text": "..."}}], "status": "OK"}`
  - Goong Place Detail response: `{"result": {"name": "...", "formatted_address": "...", "geometry": {"location": {"lat": ..., "lng": ...}}}, "status": "OK"}`

  **Acceptance Criteria**:
  - [ ] `test/food_wheel/places_test.exs` exists with Goong API tests
  - [ ] Tests cover: success, HTTP errors (403, 429), missing key, empty results, invalid JSON
  - [ ] Tests verify two-step pattern: AutoComplete called first, then Detail
  - [ ] Tests verify Google Maps link format: `https://www.google.com/maps?q={lat},{lng}`
  - [ ] `mix test test/food_wheel/places_test.exs` passes

  **QA Scenarios**:

  ```
  Scenario: Tests pass
    Tool: Bash
    Steps:
      1. Run `GOONG_API_KEY=test mix test test/food_wheel/places_test.exs`
      2. Verify exit code 0
    Expected Result: All tests pass
    Evidence: .sisyphus/evidence/task-3-tests.txt
  ```

  **Commit**: YES
  - Message: `test(goong): update tests for Goong.io API format`
  - Files: `test/food_wheel/places_test.exs`

---

## Final Verification Wave

- [x] F1. **End-to-end verification** — `quick`
  Verify the full chain: config loads → module compiles → tests pass → no references to old Google Places config remain.

  **QA Scenarios**:

  ```
  Scenario: Full test suite passes
    Tool: Bash
    Steps:
      1. Run `GOONG_API_KEY=test GOOGLE_CLIENT_ID=test GOOGLE_CLIENT_SECRET=test GEMINI_API_KEY=test mix test`
      2. Verify exit code 0
    Expected Result: All tests pass, no regressions
    Evidence: .sisyphus/evidence/f1-full-tests.txt

  Scenario: No references to old Google Places config
    Tool: Bash
    Steps:
      1. Run `grep -r "google_places\|GOOGLE_PLACES_API_KEY" lib/ config/ .env.example`
      2. Verify no matches found
    Expected Result: No references to old config remain
    Evidence: .sisyphus/evidence/f1-no-old-refs.txt

  Scenario: Config loads GOONG_API_KEY correctly
    Tool: Bash
    Steps:
      1. Run `GOONG_API_KEY=test_key mix run -e "IO.inspect(Application.get_env(:food_wheel, :goong))"`
      2. Verify output shows `[api_key: "test_key"]`
    Expected Result: Config reads Goong API key correctly
    Evidence: .sisyphus/evidence/f1-config-load.txt
  ```

---

## Commit Strategy

- **Tasks 1+2**: `feat(goong): replace Google Places API with Goong.io API`
- **Task 3**: `test(goong): update tests for Goong.io API format`

---

## Success Criteria

### Verification Commands
```bash
GOONG_API_KEY=test mix compile                                    # Expected: clean compile
GOONG_API_KEY=test mix test test/food_wheel/places_test.exs      # Expected: all pass
GOONG_API_KEY=test mix test                                       # Expected: all pass
grep -r "google_places" lib/ config/ .env.example                # Expected: no matches
```

### Final Checklist
- [ ] `search_restaurants/3` returns same data format: `%{name, url, address}`
- [ ] Google Maps links constructed from coordinates
- [ ] No references to `:google_places` or `GOOGLE_PLACES_API_KEY` remain
- [ ] All tests pass
- [ ] No regressions in other modules

---

## Goong.io API Reference

### AutoComplete Endpoint
```
GET https://rsapi.goong.io/Place/AutoComplete
  ?input={query}
  &api_key={key}
  &location={lat},{lng}
  &limit=6
  &radius=10
```

Response:
```json
{
  "predictions": [
    {
      "place_id": "...",
      "description": "91 Trung Kính, Trung Hòa, Cầu Giấy, Hà Nội",
      "structured_formatting": {
        "main_text": "91 Trung Kính",
        "secondary_text": "Trung Hòa, Cầu Giấy, Hà Nội"
      }
    }
  ],
  "status": "OK"
}
```

### Place Detail Endpoint
```
GET https://rsapi.goong.io/Place/Detail
  ?place_id={id}
  &api_key={key}
```

Response:
```json
{
  "result": {
    "place_id": "...",
    "name": "91 Trung Kính",
    "formatted_address": "Phường Trung Hòa, Quận Cầu Giấy, Thành phố Hà Nội",
    "geometry": {
      "location": {
        "lat": 21.0137625240001,
        "lng": 105.798267363
      }
    }
  },
  "status": "OK"
}
```

### Google Maps Link Format
```
https://www.google.com/maps?q={lat},{lng}
```
