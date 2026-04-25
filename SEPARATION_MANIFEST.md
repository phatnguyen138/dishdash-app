# Source Separation Manifest

Purpose: ensure complete separation of Phoenix implementation from legacy React MVP without losing files.

## Active implementation root

- Phoenix work: repository root (`lib/`, `priv/`, `config/`)

## Legacy implementation root

- React/Firebase MVP archive: `legacy_react_mvp/`

## Files moved into `legacy_react_mvp/`

- `src/App.tsx`
- `src/main.tsx`
- `src/firebase.ts`
- `src/index.css`
- `index.html`
- `vite.config.ts`
- `tsconfig.json`
- `package.json`
- `package-lock.json`
- `.env.example`
- `firebase-applet-config.json`
- `firebase-blueprint.json`
- `firestore.rules`

## Files intentionally kept at repo root

- `AGENTS.md` (migration guard)
- `MVP_TO_PHOENIX_MIGRATION.md` (conversion blueprint)
- `README.md` (repo-level notes)
- `.gitignore`
- `metadata.json`

## Verification checklist

- [x] No React runtime files remain at repo root.
- [x] Legacy React files are grouped under `legacy_react_mvp/`.
- [x] Phoenix source is promoted to repository root.
- [x] Migration guard updated to reference `legacy_react_mvp/` paths.
