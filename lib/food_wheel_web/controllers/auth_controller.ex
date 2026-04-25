defmodule FoodWheelWeb.AuthController do
  use FoodWheelWeb, :controller

  alias FoodWheel.Accounts
  alias FoodWheelWeb.Auth

  def request(conn, _params) do
    # Ueberauth should intercept this in the pipeline and redirect to Google.
    # If this action is reached, it means Ueberauth did not handle the request.
    conn
    |> put_flash(:error, "Authentication provider not available")
    |> redirect(to: "/login")
  end

  def callback(%{assigns: %{ueberauth_auth: auth}} = conn, _params) do
    attrs = Accounts.google_user_from_auth(auth)

    case Accounts.upsert_google_user(attrs) do
      {:ok, user} ->
        conn
        |> Auth.log_in_user(user)
        |> put_flash(:info, "Đăng nhập Google thành công")
        |> redirect(to: "/")

      {:error, _changeset} ->
        conn
        |> put_flash(:error, "Không thể đăng nhập Google. Vui lòng thử lại.")
        |> redirect(to: "/")
    end
  end

  def callback(conn, _params) do
    conn
    |> put_flash(:error, "Đăng nhập Google thất bại.")
    |> redirect(to: "/")
  end

  def sign_out(conn, _params) do
    conn
    |> Auth.log_out_user()
    |> put_flash(:info, "Đã đăng xuất")
    |> redirect(to: "/login")
  end
end
