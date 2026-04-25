defmodule FoodWheelWeb.Router do
  use FoodWheelWeb, :router

  pipeline :browser do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(:put_root_layout, html: {FoodWheelWeb.Layouts, :root})
    plug(:protect_from_forgery)
    plug(:put_secure_browser_headers)
    plug(Ueberauth)
    plug(FoodWheelWeb.Auth, :fetch_current_user)
  end

  pipeline :require_authenticated_user do
    plug(FoodWheelWeb.Auth, :require_authenticated_user)
  end

  scope "/", FoodWheelWeb do
    pipe_through(:browser)

    live("/login", LoginLive)
    get("/auth/sign_out", AuthController, :sign_out)
    delete("/auth/sign_out", AuthController, :sign_out)
    get("/auth/:provider", AuthController, :request)
    get("/auth/:provider/callback", AuthController, :callback)
    post("/auth/:provider/callback", AuthController, :callback)
  end

  scope "/", FoodWheelWeb do
    pipe_through([:browser, :require_authenticated_user])

    live("/", WheelLive)
    live("/matches", MatchesLive)
    live("/chats", ChatsLive)
    live("/journal", JournalLive)
  end
end
