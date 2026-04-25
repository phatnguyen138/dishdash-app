# Food Wheel (Phoenix Root)

Phoenix source is now the primary project at repository root.

## Docker (Deployment only)

This repository now includes a deployment-focused Docker layout:

- `Dockerfile` (multi-stage: `build`, `runtime`)
- `docker-compose.yml` (deployment-oriented runtime)
- `docker-compose.prod.yml` (production runtime with healthcheck)
- `.dockerignore`
- `docker/entrypoint-prod.sh`
- `.env.example`

### Local development (no Docker)

Use native `mix` workflow for faster iteration:

1. Install deps:
   - `mix deps.get`
2. Setup database:
   - `mix ecto.setup`
3. Run app:
   - `mix phx.server`

### Production-style run

1. Prepare `.env` with production values.
2. Build and run runtime image:
   - `docker compose up --build -d`
3. Optional migration at boot:
   - set `RUN_MIGRATIONS=true` in `.env`

Alternative production compose file:

- `docker compose -f docker-compose.prod.yml up --build -d`

## Important prerequisite

The repository currently needs core Phoenix project files (notably `mix.exs` and `mix.lock`) restored/added at root to make Docker builds fully runnable. Docker scaffolding is ready, but compile/release steps depend on those files.

## Professional deployment notes

- Use `.env` as compose input only; in production inject secrets from your platform secret manager.
- Pin image tags in deployment pipelines (avoid `latest`).
- Prefer running migrations as a separate release task/job during deploy, then start app containers.

## Project layout

- Active app source:
  - `lib/`
  - `priv/`
  - `config/`
- Legacy React MVP archive:
  - `legacy_react_mvp/`

## Migration documents

- `AGENTS.md` - parity guard and removal policy
- `MVP_TO_PHOENIX_MIGRATION.md` - conversion blueprint
- `SEPARATION_MANIFEST.md` - file separation verification

## Google auth + LiveView routes

Use these snippets when wiring your Phoenix app router:

- `docs/router_auth.snippet.ex`
- `docs/router_live_routes.snippet.ex`

## Runtime config template

- `config/runtime.example.exs`

Copy/merge into your real `config/runtime.exs` and set:

- `DATABASE_URL`
- `GOOGLE_CLIENT_ID`
- `GOOGLE_CLIENT_SECRET`
- `GEMINI_API_KEY`
