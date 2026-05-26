# Food Wheel

Social food-matching app — spin a cuisine wheel, find nearby restaurants and people, chat, and journal your dining experiences.

Built with **Phoenix LiveView** + **Elixir** + **Postgres**.

## Quick Start

### Local development (no Docker)

```bash
mix deps.get
cd assets && npm install && cd ..
mix ecto.setup
mix phx.server
```

### Production (Docker)

```bash
cp .env.example .env   # fill in secrets
docker compose up --build -d
```

Set `RUN_MIGRATIONS=true` in `.env` to auto-run migrations at boot.

For production with healthchecks:

```bash
docker compose -f docker-compose.prod.yml up --build -d
```

## Environment Variables

| Variable | Required | Purpose |
|----------|----------|---------|
| `DATABASE_URL` | Yes | Postgres connection string |
| `SECRET_KEY_BASE` | Yes | Phoenix session secret |
| `GOOGLE_CLIENT_ID` | Yes | Google OAuth |
| `GOOGLE_CLIENT_SECRET` | Yes | Google OAuth |
| `GEMINI_API_KEY` | Yes | AI restaurant suggestions |
| `GOONG_API_KEY` | Yes | Goong Places API |
| `GEMINI_MODEL` | No | Defaults to `gemini-2.5-flash` |
| `POOL_SIZE` | No | DB pool size (default: 10) |
| `PORT` | No | HTTP port (default: 4000) |
| `PHX_HOST` | No | External host (default: example.com) |

See `config/runtime.example.exs` for the full template.

## Project Layout

```
lib/food_wheel/          # Business logic (contexts)
lib/food_wheel_web/      # LiveViews, components, router
priv/repo/migrations/    # Ecto migrations
config/                  # App config
assets/                  # JS/CSS source (esbuild)
docs/                    # Reference docs and snippets
legacy_react_mvp/        # Archived React MVP (do not delete until UAT complete)
```

## Documentation

| File | Purpose |
|------|---------|
| `AGENTS.md` | Migration parity checklist and removal policy |
| `docs/MVP_TO_PHOENIX_MIGRATION.md` | React → Phoenix conversion blueprint |
| `docs/OPERATIONS_READINESS.md` | Deployment runbook and smoke checks |
| `docs/UAT_CHECKLIST.md` | Manual UAT checklist |
| `docs/UAT_EXECUTION_LOG.md` | UAT execution log template |
| `docs/UAT_SMOKE_RESULTS.md` | Automated smoke test results |
| `docs/router_auth.snippet.ex` | Auth router snippet |
| `docs/router_live_routes.snippet.ex` | LiveView routes snippet |

## Deployment Notes

- Use `.env` for compose input only; inject secrets from a platform secret manager in production.
- Pin image tags in deployment pipelines (avoid `latest`).
- Prefer running migrations as a separate release task during deploy.