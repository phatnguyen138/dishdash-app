.PHONY: help deps setup server dev test format clean reset console migrate migrate.seed assets assets.deploy assets.setup

# Load .env into environment for all targets that need it
define source_env
	set -a && source .env && set +a
endef

help: ## Show this help
	@echo "Available commands:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'

deps: ## Install Elixir dependencies
	mix deps.get

assets.setup: deps ## Install esbuild (called automatically)
	mix esbuild.install

assets: assets.setup ## Build static assets (JS/CSS)
	mix esbuild default

assets.deploy: assets.setup ## Build assets for production
	MIX_ENV=prod mix esbuild default --minify

setup: deps assets ## Setup project (deps + assets + database)
	$(call source_env)
	mix ecto.setup

dev: assets ## Start Phoenix server in development (loads .env)
	$(call source_env)
	mix phx.server

server: dev ## Alias for dev

test: ## Run the test suite (loads .env)
	$(call source_env)
	mix test

format: ## Format Elixir code
	mix format

clean: ## Clean build artifacts
	mix clean
	rm -rf _build

reset: ## Reset the database (drop, create, migrate, seed)
	$(call source_env)
	mix ecto.reset

migrate: ## Run database migrations
	$(call source_env)
	mix ecto.migrate

migrate.seed: migrate ## Run migrations then seed
	$(call source_env)
	mix run priv/repo/seeds.exs

console: ## Start IEx with the app loaded (loads .env)
	$(call source_env)
	iex -S mix

shell: ## Open a shell with .env loaded
	$(call source_env)
	exec $$SHELL
