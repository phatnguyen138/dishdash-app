defmodule FoodWheelWeb.LoginLive do
  use FoodWheelWeb, :live_view

  @impl true
  def mount(_params, session, socket) do
    already_logged_in = is_binary(session["current_user_id"]) or is_binary(session["user_id"])

    if already_logged_in do
      {:ok, push_navigate(socket, to: "/")}
    else
      {:ok,
       socket
       |> assign(:page_title, "Đăng nhập")
       |> assign(:active_tab, nil)}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-[#F1F2F6] text-[#2f3542] flex items-center justify-center px-6">
      <div class="w-full max-w-sm bg-white rounded-3xl p-6 shadow-sm">
        <h1 class="text-2xl font-black text-center">Hôm Nay Ăn Gì?</h1>
        <p class="text-sm text-[#747d8c] text-center mt-2">Đăng nhập nhanh bằng Google để tìm bạn ăn cùng.</p>

        <a href="/auth/google" class="mt-6 w-full block text-center bg-[#FF4757] text-white font-bold py-3 rounded-2xl">
          Đăng nhập với Google
        </a>
      </div>
    </div>
    """
  end
end
