import Config

# Merge these into your Phoenix config/runtime.exs

config :food_wheel, FoodWheel.Repo,
  url: System.fetch_env!("DATABASE_URL"),
  pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10")

config :ueberauth, Ueberauth,
  providers: [google: {Ueberauth.Strategy.Google, [default_scope: "email profile"]}]

config :ueberauth, Ueberauth.Strategy.Google.OAuth,
  client_id: System.fetch_env!("GOOGLE_CLIENT_ID"),
  client_secret: System.fetch_env!("GOOGLE_CLIENT_SECRET")

config :food_wheel, :gemini,
  api_key: System.fetch_env!("GEMINI_API_KEY"),
  model: System.get_env("GEMINI_MODEL") || "gemini-2.5-flash"
