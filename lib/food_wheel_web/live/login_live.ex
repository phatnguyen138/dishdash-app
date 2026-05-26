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
  def handle_event("continue_anonymous", _params, socket) do
    {:noreply, push_navigate(socket, to: "/?anon=true")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-[#F1F2F6] text-[#2f3542] flex items-center justify-center px-6">
      <div class="w-full max-w-sm bg-white rounded-3xl p-6 shadow-sm">
        <div class="text-center mb-6">
          <div class="text-4xl mb-3">🍜</div>
          <h1 class="text-2xl font-black">Hôm Nay Ăn Gì?</h1>
          <p class="text-sm text-[#747d8c] mt-2">Quay vòng chọn món, tìm quán ngon gần bạn.</p>
        </div>

        <a href="/auth/google" class="w-full block text-center bg-[#FF4757] text-white font-bold py-3 rounded-2xl hover:bg-[#e8414d] transition-colors">
          Đăng nhập với Google
        </a>

        <div class="flex items-center gap-3 my-5">
          <div class="flex-1 h-px bg-[#ddd]"></div>
          <span class="text-xs text-[#747d8c]">hoặc</span>
          <div class="flex-1 h-px bg-[#ddd]"></div>
        </div>

        <button phx-click="continue_anonymous" class="w-full block text-center bg-white text-[#2f3542] font-bold py-3 rounded-2xl border-2 border-[#ddd] hover:border-[#2f3542] transition-colors">
          Dùng không cần đăng nhập
        </button>

        <p class="text-xs text-[#747d8c] text-center mt-4">
          Đăng nhập để dùng tính năng kết đôi, nhắn tin và lưu nhật ký.
        </p>
      </div>
    </div>
    """
  end
end