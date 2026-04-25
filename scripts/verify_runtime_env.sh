#!/usr/bin/env bash
set -euo pipefail

required=(
  DATABASE_URL
  SECRET_KEY_BASE
  GOOGLE_CLIENT_ID
  GOOGLE_CLIENT_SECRET
  GEMINI_API_KEY
)

missing=()
for name in "${required[@]}"; do
  value="${!name:-}"
  if [[ -z "$value" ]]; then
    missing+=("$name")
    continue
  fi

  if [[ "$value" == "replace_me" || "$value" == "replace_with_mix_phx_gen_secret" ]]; then
    missing+=("$name (placeholder value)")
  fi
done

if [[ ${#missing[@]} -gt 0 ]]; then
  printf -- "Missing required runtime env vars:\n"
  for m in "${missing[@]}"; do
    printf -- "- %s\n" "$m"
  done
  exit 1
fi

printf -- "All required runtime env vars are present.\n"
