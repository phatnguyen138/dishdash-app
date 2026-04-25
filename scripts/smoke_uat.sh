#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${BASE_URL:-http://127.0.0.1:4000}"

check_code() {
  local path="$1"
  local expected="$2"
  local code
  code=$(curl -sS -o /tmp/foodwheel_smoke_body -w "%{http_code}" "$BASE_URL$path")
  if [[ "$code" != "$expected" ]]; then
    echo "FAIL: $path expected HTTP $expected got $code"
    exit 1
  fi
  echo "OK: $path -> $code"
}

check_redirect_to_login() {
  local path="$1"
  local location
  location=$(curl -sS -I "$BASE_URL$path" | awk 'tolower($1)=="location:" {print $2}' | tr -d '\r' | tail -n 1)
  if [[ "$location" != "/login" && "$location" != *"/login" ]]; then
    echo "FAIL: $path expected redirect to /login, got '$location'"
    exit 1
  fi
  echo "OK: $path redirects to /login"
}

check_redirect_exact() {
  local path="$1"
  local expected="$2"
  local location
  location=$(curl -sS -I "$BASE_URL$path" | awk 'tolower($1)=="location:" {print $2}' | tr -d '\r' | tail -n 1)
  if [[ "$location" != "$expected" ]]; then
    echo "FAIL: $path expected redirect to $expected, got '$location'"
    exit 1
  fi
  echo "OK: $path redirects to $expected"
}

check_code "/login" "200"
check_redirect_to_login "/"
check_redirect_to_login "/matches"
check_redirect_to_login "/chats"
check_redirect_to_login "/journal"
check_redirect_exact "/auth/sign_out" "/login"

echo "Smoke UAT checks passed."
