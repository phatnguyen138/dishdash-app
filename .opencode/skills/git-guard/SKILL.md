---
name: git-guard
description: Enforce git hygiene in the food_wheel repo. Use when starting work, after file edits, and before finishing. Checks git status for uncommitted changes, ensures no credentials leak, and commits successful changes. Triggers on any task involving code changes, file modifications, or plan execution in this repo.
---

# Git Guard Skill

Enforce git hygiene for the food_wheel project. Run these checks at key points during any task that modifies files.

## When to run

1. **Before starting work** — check for dirty state
2. **After making file changes** — verify what changed
3. **After a plan executes successfully** — commit the changes

## Mandatory checks

### 1. Pre-work: check git status

Before making any changes, run:

```bash
git status
git diff --stat
```

If there are unexpected uncommitted changes, report them to the user before proceeding.

### 2. Post-edit: verify changes

After editing files, always run:

```bash
git status
git diff --stat
```

Review the diff summary to confirm:
- Only intended files were modified
- No credential files (.env, .pem, .key) are staged
- No generated/build artifacts are staged (priv/static/assets/app.js, priv/static/assets/app.css, node_modules)
- No .sisyphus/ artifacts are staged

### 3. Credential leak check

Before committing, always verify:

```bash
git diff --cached | grep -iE '(api_key|secret|password|token|credential|private_key)' || echo "No credential patterns found"
```

If any matches are found, **do not commit** — warn the user and exclude the file.

### 4. Commit after successful plan execution

When a plan or task completes successfully:

1. Stage only the intended files (never `git add .`):
   ```bash
   git add <specific files>
   ```

2. Write a conventional commit message:
   - `feat:` for new features
   - `fix:` for bug fixes
   - `refactor:` for code restructuring
   - `chore:` for maintenance, config, docs
   - `test:` for test additions/changes
   - `style:` for formatting only

3. Commit:
   ```bash
   git commit -m "<type>: <concise description>"
   ```

4. Verify the commit:
   ```bash
   git log --oneline -1
   git status
   ```

### 5. Never auto-push

Do **not** push to remote unless the user explicitly asks. Committing is safe; pushing should be intentional.

## Files to never commit

These patterns must never be staged:

- `.env` (use `.env.example` for templates)
- `*.pem`, `*.key`, `*.cert`
- `.sisyphus/` (agent artifacts)
- `priv/static/assets/app.js` (built asset)
- `priv/static/assets/app.css` (built asset)
- `node_modules/`
- `_build/`, `deps/`
- `CURRENT_IMPLEMENTATION.md`, `IMPROVE_PLAN.md`, `SEPARATION_MANIFEST.md` (root-level planning noise)

## Repo-specific context

- Project: food_wheel (Phoenix LiveView app)
- Branch: main
- Key directories: `lib/`, `priv/`, `config/`, `assets/`, `docs/`, `test/`
- Legacy code: `legacy_react_mvp/` (do not delete until UAT complete)
- Migration guard: see `AGENTS.md` for parity checklist