FROM hexpm/elixir:1.17.3-erlang-27.0.1-debian-bookworm-20240701 AS build-base

ENV LANG=C.UTF-8
WORKDIR /app

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    git \
    curl \
    ca-certificates \
    nodejs \
    npm \
    inotify-tools \
    && rm -rf /var/lib/apt/lists/*

RUN mix local.hex --force && mix local.rebar --force

FROM build-base AS build

ENV MIX_ENV=prod

COPY mix.exs mix.lock ./
COPY config ./config
RUN mix deps.get --only prod
RUN mix deps.compile

COPY . .

RUN if [ -d assets ]; then cd assets && npm install && cd .. && ESBUILD_PATH="./assets/node_modules/.bin/esbuild" mix assets.deploy; fi
RUN mix compile
RUN mix release

FROM debian:bookworm-slim AS runtime

ENV LANG=C.UTF-8
WORKDIR /app

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    openssl \
    libstdc++6 \
    && rm -rf /var/lib/apt/lists/*

COPY --from=build /app/_build/prod/rel/food_wheel /app
COPY docker/entrypoint-prod.sh /app/entrypoint.sh

RUN chmod +x /app/entrypoint.sh

EXPOSE 4000
ENTRYPOINT ["/app/entrypoint.sh"]
