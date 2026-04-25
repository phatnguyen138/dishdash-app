defmodule FoodWheel.Repo do
  use Ecto.Repo,
    otp_app: :food_wheel,
    adapter: Ecto.Adapters.Postgres
end
