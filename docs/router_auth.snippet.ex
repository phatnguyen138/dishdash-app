import Ueberauth

pipeline :browser do
  plug(FoodWheelWeb.Auth, :fetch_current_user)
end

pipeline :require_authenticated_user do
  plug(FoodWheelWeb.Auth, :require_authenticated_user)
end

scope "/", FoodWheelWeb do
  pipe_through(:browser)

  live("/login", LoginLive)
  get("/auth/:provider", AuthController, :request)
  get("/auth/:provider/callback", AuthController, :callback)
  post("/auth/:provider/callback", AuthController, :callback)
  get("/auth/sign_out", AuthController, :sign_out)
  delete("/auth/sign_out", AuthController, :sign_out)
end
