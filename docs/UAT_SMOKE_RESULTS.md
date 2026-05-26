# UAT Smoke Results

Automated smoke checks that can run without real Google credentials:

- `/login` returns 200
- protected routes redirect to `/login` when unauthenticated:
  - `/`
  - `/matches`
  - `/chats`
  - `/journal`
- `/auth/sign_out` redirects to `/login`

Run command:

```bash
./scripts/smoke_uat.sh
```

Latest local run result:

- Status: PASS
- Evidence:
  - `/login` -> 200
  - `/` -> redirect to `/login`
  - `/matches` -> redirect to `/login`
  - `/chats` -> redirect to `/login`
  - `/journal` -> redirect to `/login`
  - `/auth/sign_out` -> redirect to `/login`

Manual UAT still required for:

- Real Google login success flow
- Full feature interactions with authenticated users
- End-to-end parity behavior under realistic data
