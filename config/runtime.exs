import Config
import Dotenvy

source!([Path.absname(".env"), System.get_env()])

if config_env() == :prod do
  database_url =
    env!("DATABASE_URL", :string!) ||
      raise "environment variable DATABASE_URL is missing. Example: ecto://USER:PASS@HOST/DB"

  secret_key_base =
    env!("SECRET_KEY_BASE", :string!) ||
      raise "environment variable SECRET_KEY_BASE is missing. Generate with: mix phx.gen.secret"

  host = env!("PHX_HOST", :string, "example.com")
  port = env!("PORT", :integer, 4000)

  config :food_wheel, FoodWheel.Repo,
    url: database_url,
    pool_size: env!("POOL_SIZE", :integer, 10),
    socket_options:
      if(env!("ECTO_IPV6", :string, "false") in ["true", "1"], do: [:inet6], else: [])

  config :food_wheel, FoodWheelWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [ip: {0, 0, 0, 0}, port: port],
    secret_key_base: secret_key_base,
    server: true
end

config :ueberauth, Ueberauth.Strategy.Google.OAuth,
  client_id: env!("GOOGLE_CLIENT_ID", :string!),
  client_secret: env!("GOOGLE_CLIENT_SECRET", :string!)

config :food_wheel, :gemini,
  api_key: env!("GEMINI_API_KEY", :string!),
  model: env!("GEMINI_MODEL", :string, "gemini-2.5-flash")

# Goong.io API (New) - enable at: https://goong.io
config :food_wheel, :goong, api_key: env!("GOONG_API_KEY", :string!)
