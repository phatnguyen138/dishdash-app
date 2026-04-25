import Config

config :food_wheel, FoodWheel.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "food_wheel_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: 10

config :food_wheel, FoodWheelWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "testsecretkeybase_testsecretkeybase_testsecretkeybase_123",
  server: false

config :logger, level: :warning
