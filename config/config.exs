import Config

config :food_wheel,
  ecto_repos: [FoodWheel.Repo],
  generators: [binary_id: true]

config :food_wheel, FoodWheelWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: FoodWheelWeb.ErrorHTML, json: FoodWheelWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: FoodWheel.PubSub,
  live_view: [signing_salt: "foodwheel-salt"]

config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

config :swoosh, :api_client, false

config :phoenix, :json_library, Jason

config :ueberauth, Ueberauth,
  providers: [google: {Ueberauth.Strategy.Google, [default_scope: "email profile"]}]

config :esbuild,
  version: "0.17.11",
  default: [
    args:
      ~w(js/app.js --bundle --target=es2017 --outdir=../priv/static/assets --external:/fonts/* --external:/images/*),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => Path.expand("../deps", __DIR__)}
  ]

import_config "#{config_env()}.exs"
