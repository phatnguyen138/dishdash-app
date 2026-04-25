defmodule FoodWheelWeb.MatchesLive do
  use FoodWheelWeb, :live_view
  alias Phoenix.LiveView.JS

  alias FoodWheel.Accounts
  alias FoodWheel.Chat
  alias FoodWheel.Matching

  @impl true
  def mount(_params, session, socket) do
    current_user = current_user_from_session(session)

    {:ok,
     socket
     |> assign(:page_title, "Kết đôi")
     |> assign(:active_tab, :matches)
     |> assign(:current_user, current_user)
     |> assign(:profiles, %{})
     |> assign(:candidates, [])
     |> assign(:match_error, nil)
     |> assign(:incoming, [])
     |> assign(:accepted, [])
     |> assign(:outgoing, [])
     |> load_match_state()}
  end

  @impl true
  def handle_event("send_request", %{"target-id" => target_id}, socket) do
    with %{} = current_user <- socket.assigns.current_user,
         %{} = target <- Accounts.get_user(target_id),
         {:ok, _match} <-
           Matching.request_match(
             current_user,
             target,
             current_user.last_food || "Món chưa chọn",
             current_user.last_cuisine || "Cuisine chưa chọn"
           ) do
      {:noreply, socket |> assign(:match_error, nil) |> load_match_state()}
    else
      _ -> {:noreply, assign(socket, :match_error, "Không thể gửi lời mời kết đôi.")}
    end
  end

  @impl true
  def handle_event("accept", %{"id" => match_id}, socket) do
    with %{} = match <- Matching.get_match(match_id),
         {:ok, accepted} <- Matching.accept_match(match),
         {:ok, _room} <- Chat.ensure_room_for_match(accepted) do
      {:noreply, socket |> assign(:match_error, nil) |> load_match_state()}
    else
      _ -> {:noreply, assign(socket, :match_error, "Không thể chấp nhận kết đôi.")}
    end
  end

  @impl true
  def handle_event("unmatch", %{"id" => match_id}, socket) do
    with %{} = match <- Matching.get_match(match_id),
         {:ok, _deleted} <- Matching.unmatch(match) do
      {:noreply, socket |> assign(:match_error, nil) |> load_match_state()}
    else
      _ -> {:noreply, assign(socket, :match_error, "Không thể hủy kết đôi.")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-[#F1F2F6] text-[#2f3542] p-6 pb-24">
      <div class="flex items-start justify-between gap-3 mb-2">
        <h1 class="text-2xl font-black">Kết đôi</h1>
        <div class="text-right">
          <p class="text-xs text-[#747d8c] truncate max-w-[150px]"><%= @current_user && (@current_user.display_name || @current_user.email || @current_user.google_uid) %></p>
          <a href="/auth/sign_out" class="text-xs text-[#FF4757] underline">Đăng xuất</a>
        </div>
      </div>
      <p class="text-sm text-[#747d8c] mb-6">Danh sách lời mời, kèo đã chốt và yêu cầu đang chờ.</p>

      <p :if={@match_error} class="text-xs text-amber-600 mb-3"><%= @match_error %></p>

      <section class="bg-white rounded-3xl p-5 shadow-sm mb-4 transition-all duration-300" phx-mounted={JS.transition({"ease-out duration-200", "opacity-0 translate-y-2", "opacity-100 translate-y-0"})}>
        <h2 class="font-bold mb-2">Gợi ý người dùng để kết đôi</h2>
        <div class="space-y-2">
          <div :for={u <- @candidates} class="flex items-center justify-between bg-[#F8F9FB] rounded-xl px-3 py-2">
            <div>
              <p class="font-semibold text-sm"><%= u.display_name || u.email || u.google_uid %></p>
              <p class="text-xs text-[#747d8c]">Thèm: <%= u.last_food || "(chưa rõ)" %></p>
            </div>
            <button phx-click="send_request" phx-value-target-id={u.id} class="bg-[#FF4757] text-white px-3 py-1.5 rounded-lg text-xs font-bold">
              KẾT ĐÔI
            </button>
          </div>
          <p :if={@candidates == []} class="text-sm text-[#747d8c]">Chưa có ứng viên mới.</p>
        </div>
      </section>

      <section class="bg-white rounded-3xl p-5 shadow-sm mb-4 transition-all duration-300" phx-mounted={JS.transition({"ease-out duration-200", "opacity-0 translate-y-2", "opacity-100 translate-y-0"})}>
        <h2 class="font-bold mb-2">Lời mời kết đôi</h2>
        <div class="space-y-2">
          <div :for={m <- @incoming} class="flex items-center justify-between bg-[#F8F9FB] rounded-xl px-3 py-2">
            <div>
              <p class="font-semibold text-sm"><%= profile_name(@profiles, Matching.other_user_id(m, @current_user.id)) %></p>
              <p class="text-xs text-[#747d8c]"><%= m.food %> • <%= m.cuisine %></p>
            </div>
            <button phx-click="accept" phx-value-id={m.id} class="bg-[#2f3542] text-white px-3 py-1.5 rounded-lg text-xs font-bold">
              CHẤP NHẬN
            </button>
          </div>
          <p :if={@incoming == []} class="text-sm text-[#747d8c]">Không có lời mời mới.</p>
        </div>
      </section>

      <section class="bg-white rounded-3xl p-5 shadow-sm mb-4 transition-all duration-300" phx-mounted={JS.transition({"ease-out duration-200", "opacity-0 translate-y-2", "opacity-100 translate-y-0"})}>
        <h2 class="font-bold mb-2">Đã kết đôi</h2>
        <div class="space-y-2">
          <div :for={m <- @accepted} class="flex items-center justify-between bg-[#F8F9FB] rounded-xl px-3 py-2">
            <div>
              <p class="font-semibold text-sm"><%= profile_name(@profiles, Matching.other_user_id(m, @current_user.id)) %></p>
              <p class="text-xs text-[#747d8c]"><%= m.food %> • <%= m.cuisine %></p>
            </div>
            <button phx-click="unmatch" phx-value-id={m.id} class="bg-[#FF4757] text-white px-3 py-1.5 rounded-lg text-xs font-bold">
              HỦY
            </button>
          </div>
          <p :if={@accepted == []} class="text-sm text-[#747d8c]">Chưa có kèo nào được chốt.</p>
        </div>
      </section>

      <section class="bg-white rounded-3xl p-5 shadow-sm transition-all duration-300" phx-mounted={JS.transition({"ease-out duration-200", "opacity-0 translate-y-2", "opacity-100 translate-y-0"})}>
        <h2 class="font-bold mb-2">Đang chờ phản hồi</h2>
        <div class="space-y-2">
          <div :for={m <- @outgoing} class="flex items-center justify-between bg-[#F8F9FB] rounded-xl px-3 py-2">
            <div>
              <p class="font-semibold text-sm"><%= profile_name(@profiles, Matching.other_user_id(m, @current_user.id)) %></p>
              <p class="text-xs text-[#747d8c]"><%= m.food %> • <%= m.cuisine %></p>
            </div>
            <button phx-click="unmatch" phx-value-id={m.id} class="bg-[#747d8c] text-white px-3 py-1.5 rounded-lg text-xs font-bold">
              HỦY YÊU CẦU
            </button>
          </div>
          <p :if={@outgoing == []} class="text-sm text-[#747d8c]">Không có yêu cầu đang chờ.</p>
        </div>
      </section>

      <nav class="fixed bottom-0 left-0 right-0 bg-white border-t border-[#ececec] z-30">
        <div class="max-w-md mx-auto grid grid-cols-4">
          <a href="/" class={tab_class(@active_tab == :wheel)}>Vòng quay</a>
          <a href="/matches" class={tab_class(@active_tab == :matches)}>Kết đôi</a>
          <a href="/chats" class={tab_class(@active_tab == :chats)}>Tin nhắn</a>
          <a href="/journal" class={tab_class(@active_tab == :journal)}>Nhật ký</a>
        </div>
      </nav>
    </div>
    """
  end

  defp tab_class(true),
    do: "text-center py-3 text-xs font-black text-[#FF4757]"

  defp tab_class(false),
    do: "text-center py-3 text-xs font-bold text-[#747d8c]"

  defp load_match_state(socket) do
    current_user = socket.assigns.current_user

    if current_user do
      sections = Matching.list_matches_by_section(current_user.id)
      candidates = Matching.list_candidate_users(current_user)

      profile_ids =
        (sections.incoming ++ sections.accepted ++ sections.outgoing)
        |> Enum.flat_map(&[&1.user_a_id, &1.user_b_id])
        |> Enum.reject(&(&1 == current_user.id))
        |> Enum.uniq()

      profiles =
        profile_ids
        |> Accounts.list_users_by_ids()
        |> Map.new(&{&1.id, &1})

      socket
      |> assign(:incoming, sections.incoming)
      |> assign(:accepted, sections.accepted)
      |> assign(:outgoing, sections.outgoing)
      |> assign(:candidates, candidates)
      |> assign(:profiles, profiles)
    else
      socket
      |> assign(:incoming, [])
      |> assign(:accepted, [])
      |> assign(:outgoing, [])
      |> assign(:candidates, [])
      |> assign(:profiles, %{})
      |> assign(:match_error, "Chưa có current_user trong session.")
    end
  end

  defp profile_name(profiles, user_id) do
    case Map.get(profiles, user_id) do
      nil -> "Bạn cùng ăn"
      user -> user.display_name || user.email || user.google_uid || "Bạn cùng ăn"
    end
  end

  defp current_user_from_session(session) do
    cond do
      is_binary(session["user_id"]) -> Accounts.get_user(session["user_id"])
      is_binary(session["current_user_id"]) -> Accounts.get_user(session["current_user_id"])
      true -> nil
    end
  end
end
