# Operations Readiness Runbook

This runbook closes AGENTS operational readiness items with concrete execution steps.

## 1) Runtime secrets

Required environment variables:

- `DATABASE_URL`
- `SECRET_KEY_BASE`
- `GOOGLE_CLIENT_ID`
- `GOOGLE_CLIENT_SECRET`
- `GEMINI_API_KEY`
- optional: `GEMINI_MODEL`, `POOL_SIZE`, `PORT`, `PHX_HOST`

Config mapping reference:

- `config/runtime.exs`
- `config/runtime.example.exs`

Validation command pattern:

```bash
set -a; source .env; set +a
./scripts/verify_runtime_env.sh
```

## 2) Database migrations

Run on target environment:

```bash
mix ecto.create
mix ecto.migrate
```

Expected evidence:

- no migration errors
- core tables created (`users`, `matches`, `chats`, `messages`, `journal_entries`)

## 3) Diagnostics / build / tests

Run in order:

```bash
mix format --check-formatted
mix compile
mix test
```

Expected evidence:

- compile success
- test suite passing

## 4) Deployment smoke checks

After app starts:

- Open `/login`
- Authenticate with Google
- Verify protected routes (`/`, `/matches`, `/chats`, `/journal`)
- Verify sign-out returns to `/login`

## 5) AGENTS.md completion criteria

Operational readiness section can be checked only when:

1. Secrets are configured in runtime environment.
2. Migrations run successfully.
3. Compile/build/tests pass.
4. Manual UAT pass is documented.
