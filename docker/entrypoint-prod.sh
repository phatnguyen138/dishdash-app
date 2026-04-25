#!/usr/bin/env sh
set -eu

if [ ! -x /app/bin/food_wheel ]; then
  echo "ERROR: release binary /app/bin/food_wheel not found. Build stage likely failed (check mix.exs/mix.lock presence)."
  exit 1
fi

if [ "${RUN_MIGRATIONS:-false}" = "true" ]; then
  /app/bin/food_wheel eval "if Code.ensure_loaded?(FoodWheel.Release), do: FoodWheel.Release.migrate()"
fi

exec /app/bin/food_wheel start
