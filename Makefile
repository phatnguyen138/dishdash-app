.PHONY: help deps setup server dev test format clean reset console migrate migrate.seed assets assets.deploy assets.setup

help: ## Show this help
	@echo "Available commands:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'

deps: ## Install Elixir dependencies
	mix deps.get

assets.setup: deps ## Install npm deps for esbuild
	cd assets && npm install

assets: assets.setup ## Build static assets (JS/CSS)
	ESBUILD_PATH="./assets/node_modules/.bin/esbuild" mix esbuild default

assets.deploy: assets.setup ## Build assets for production
	ESBUILD_PATH="./assets/node_modules/.bin/esbuild" MIX_ENV=prod mix esbuild default --minify

setup: deps assets ## Setup project (deps + assets + database)
	set -a && source .env && set +a && mix ecto.setup

dev: assets ## Start Phoenix server in development (loads .env)
	set -a && source .env && set +a && mix phx.server

server: dev ## Alias for dev

test: ## Run the test suite (loads .env)
	set -a && source .env && set +a && mix test

format: ## Format Elixir code
	mix format

clean: ## Clean build artifacts
	mix clean
	rm -rf _build

reset: ## Reset the database (drop, create, migrate, seed)
	set -a && source .env && set +a && mix ecto.reset

migrate: ## Run database migrations
	set -a && source .env && set +a && mix ecto.migrate

migrate.seed: migrate ## Run migrations then seed
	set -a && source .env && set +a && mix run priv/repo/seeds.exs

console: ## Start IEx with the app loaded (loads .env)
	set -a && source .env && set +a && iex -S mix

shell: ## Open a shell with .env loaded
	set -a && source .env && set +a && exec $$SHELL
