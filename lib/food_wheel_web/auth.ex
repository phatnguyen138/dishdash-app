defmodule FoodWheelWeb.Auth do
  @moduledoc """
  Session helpers for Google-authenticated users.
  """

  import Plug.Conn
  import Phoenix.Controller

  alias FoodWheel.Accounts

  @session_key "current_user_id"

  def init(action), do: action

  def call(conn, action) when is_atom(action) do
    apply(__MODULE__, action, [conn, []])
  end

  def log_in_user(conn, user) do
    conn
    |> renew_session()
    |> put_session(@session_key, user.id)
    |> put_session("user_id", user.id)
  end

  def log_out_user(conn) do
    configure_session(conn, drop: true)
  end

  def fetch_current_user(conn, _opts) do
    user_id = get_session(conn, @session_key) || get_session(conn, "user_id")
    assign(conn, :current_user, if(is_binary(user_id), do: Accounts.get_user(user_id), else: nil))
  end

  def require_authenticated_user(conn, _opts) do
    if conn.assigns[:current_user] do
      conn
    else
      conn
      |> put_flash(:error, "Vui lòng đăng nhập bằng Google để tiếp tục.")
      |> redirect(to: "/login")
      |> halt()
    end
  end

  defp renew_session(conn) do
    conn
    |> configure_session(renew: true)
    |> clear_session()
  end
end
