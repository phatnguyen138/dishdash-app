defmodule FoodWheelWeb.WheelLive do
  use FoodWheelWeb, :live_view
  alias Phoenix.LiveView.JS

  alias FoodWheel.AI
  alias FoodWheel.Accounts
  alias FoodWheel.Matching
  alias FoodWheel.Wheel

  @impl true
  def mount(_params, session, socket) do
    selected_cuisine = "Vietnamese"
    current_user = current_user_from_session(session)

    {:ok,
     socket
     |> assign(:page_title, "Hôm Nay Ăn Gì?")
     |> assign(:active_tab, :wheel)
     |> assign(:cuisine_names, Wheel.cuisine_names())
     |> assign(:selected_cuisine, selected_cuisine)
     |> assign(:items, Wheel.items_for(selected_cuisine))
     |> assign(:is_spinning, false)
     |> assign(:show_result, false)
     |> assign(:winner, nil)
     |> assign(:spin_count, 0)
     |> assign(:last_extra_degrees, nil)
     |> assign(:current_user, current_user)
     |> assign(:coords, %{lat: 10.7769, lng: 106.7009})
     |> assign(:nearby_users, [])
     |> assign(:restaurants, [])
     |> assign(:pending_result, nil)
     |> assign(:spin_token, 0)
     |> assign(:spin_error, nil)}
  end

  @impl true
  def handle_event("select_cuisine", %{"cuisine" => cuisine}, socket) do
    if socket.assigns.is_spinning do
      {:noreply, socket}
    else
      {:noreply,
       socket
       |> assign(:selected_cuisine, cuisine)
       |> assign(:items, Wheel.items_for(cuisine))}
    end
  end

  @impl true
  def handle_event("spin", _params, socket) do
    if socket.assigns.is_spinning do
      {:noreply, socket}
    else
      extra_degrees = Enum.random(0..359)
      winner = Wheel.winner(socket.assigns.selected_cuisine, extra_degrees)

      current_user = socket.assigns.current_user
      coords = socket.assigns.coords

      restaurants =
        case AI.restaurants_for_spin_result(winner.name, coords) do
          {:ok, list} -> list
          {:error, _reason} -> []
        end

      {maybe_user, nearby_users, spin_error} =
        if current_user do
          case Accounts.update_last_food(
                 current_user,
                 winner.name,
                 socket.assigns.selected_cuisine
               ) do
            {:ok, updated_user} ->
              nearby =
                Matching.find_nearby_candidates(
                  updated_user,
                  winner.name,
                  socket.assigns.selected_cuisine
                )

              {updated_user, nearby, nil}

            {:error, _changeset} ->
              {current_user, [], "Không thể cập nhật trạng thái món ăn của bạn."}
          end
        else
          {nil, [], "Chưa có current_user trong session; đang chạy chế độ demo."}
        end

      {:noreply,
       socket
       |> assign(:is_spinning, true)
       |> assign(:show_result, false)
       |> assign(:winner, nil)
       |> assign(:spin_count, socket.assigns.spin_count + 1)
       |> assign(:last_extra_degrees, extra_degrees)
       |> assign(:current_user, maybe_user)
       |> assign(:pending_result, %{
         winner: winner,
         nearby_users: nearby_users,
         restaurants: restaurants
       })
       |> assign(:spin_error, spin_error)
       |> schedule_spin_finish()}
    end
  end

  @impl true
  def handle_event("close_result", _params, socket) do
    {:noreply, assign(socket, :show_result, false)}
  end

  @impl true
  def handle_info({:finish_spin, token}, socket) do
    if token == socket.assigns.spin_token do
      {:noreply, finalize_spin(socket)}
    else
      {:noreply, socket}
    end
  end

  defp finalize_spin(socket) do
    pending = socket.assigns.pending_result || %{winner: nil, nearby_users: [], restaurants: []}

    socket
    |> assign(:is_spinning, false)
    |> assign(:show_result, true)
    |> assign(:winner, pending.winner)
    |> assign(:nearby_users, pending.nearby_users)
    |> assign(:restaurants, pending.restaurants)
    |> assign(:pending_result, nil)
  end

  defp schedule_spin_finish(socket) do
    token = socket.assigns.spin_token + 1
    Process.send_after(self(), {:finish_spin, token}, 4000)
    assign(socket, :spin_token, token)
  end

  defp current_user_from_session(session) do
    cond do
      is_binary(session["user_id"]) -> Accounts.get_user(session["user_id"])
      is_binary(session["current_user_id"]) -> Accounts.get_user(session["current_user_id"])
      true -> nil
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-[#F1F2F6] text-[#2f3542] p-6 pb-24">
      <header class="mb-6">
        <div class="flex items-start justify-between gap-3">
          <div>
            <h1 class="text-2xl font-black">Hôm Nay Ăn Gì?</h1>
            <p class="text-sm text-[#747d8c]">Chọn nhóm món và quay vòng để chốt kèo.</p>
          </div>
          <div class="text-right">
            <p class="text-xs text-[#747d8c] truncate max-w-[150px]"><%= @current_user && (@current_user.display_name || @current_user.email || @current_user.google_uid) %></p>
            <a href="/auth/sign_out" class="text-xs text-[#FF4757] underline">Đăng xuất</a>
          </div>
        </div>
      </header>

      <section class="mb-6 overflow-x-auto no-scrollbar">
        <div class="flex gap-2">
          <button
            :for={cuisine <- @cuisine_names}
            phx-click="select_cuisine"
            phx-value-cuisine={cuisine}
            class={[
              "px-4 py-2 rounded-full text-xs font-bold whitespace-nowrap transition-all",
              if(@selected_cuisine == cuisine,
                do: "bg-[#FF4757] text-white",
                else: "bg-white text-[#747d8c]"
              )
            ]}
          >
            <%= cuisine %>
          </button>
        </div>
      </section>

      <section class="bg-white rounded-3xl p-6 shadow-sm transition-all duration-300 hover:shadow-md">
        <h2 class="text-lg font-bold mb-3">Món trong vòng quay (<%= @selected_cuisine %>)</h2>
        <ul class="grid grid-cols-2 gap-2 text-sm">
          <li :for={item <- @items} class="bg-[#F8F9FB] rounded-xl px-3 py-2 flex items-center gap-2">
            <span class="inline-block w-3 h-3 rounded-full" style={"background-color: #{item.color}"}></span>
            <span class="font-semibold"><%= item.name %></span>
          </li>
        </ul>

        <button
          phx-click="spin"
          class={[
            "mt-6 w-full bg-[#FF4757] text-white font-black py-3 rounded-2xl transition-all duration-300",
            if(@is_spinning, do: "opacity-70 scale-[0.99]", else: "")
          ]}
          disabled={@is_spinning}
        >
          <%= if @is_spinning, do: "Đang quay...", else: "GO" %>
        </button>
      </section>

      <div :if={@show_result and @winner} class="fixed inset-0 z-40" phx-mounted={JS.transition({"ease-out duration-200", "opacity-0", "opacity-100"})}>
        <button phx-click="close_result" class="absolute inset-0 bg-black/40 transition-opacity duration-200"></button>

        <section class="absolute bottom-0 left-0 right-0 bg-white rounded-t-[36px] p-6 z-50 max-h-[88vh] overflow-y-auto shadow-2xl transition-all duration-300" phx-mounted={JS.transition({"ease-out duration-300", "opacity-0 translate-y-6", "opacity-100 translate-y-0"})}>
          <div class="w-12 h-1.5 bg-[#ddd] rounded-full mx-auto mb-4"></div>

          <h3 class="text-2xl font-bold text-[#FF4757] text-center">Chốt món: <%= @winner.name %></h3>
          <p class="text-sm text-[#747d8c] mt-1 text-center">Quán ngon & bạn cùng ăn gần đây</p>
          <p class="text-xs text-[#747d8c] mt-1 text-center">
            extra=<%= @last_extra_degrees %>, idx=<%= FoodWheel.Wheel.winning_index(@last_extra_degrees || 0) %>
          </p>

          <p :if={@spin_error} class="text-xs text-amber-600 mt-3"><%= @spin_error %></p>

          <div class="mt-5">
            <h4 class="font-bold text-sm mb-2">Người gần bạn cùng gu (<%= length(@nearby_users) %>)</h4>
            <ul class="space-y-1 text-sm text-[#747d8c]">
              <li :for={u <- @nearby_users}>
                <span class="font-semibold text-[#2f3542]"><%= u.display_name || u.email || u.google_uid %></span>
                - <%= u.last_food || "(chưa có món)" %>
              </li>
            </ul>
          </div>

          <div class="mt-5">
            <h4 class="font-bold text-sm mb-2">Gợi ý quán (<%= length(@restaurants) %>)</h4>
            <ul class="space-y-1 text-sm text-[#747d8c]">
              <li :for={r <- @restaurants}>
                <span class="font-semibold text-[#2f3542]"><%= r.name %></span>
                <span :if={r.address}> - <%= r.address %></span>
                <a
                  :if={r.url}
                  href={r.url}
                  target="_blank"
                  rel="noopener noreferrer"
                  class="ml-2 text-[#FF4757] underline"
                >
                  Maps
                </a>
              </li>
            </ul>
          </div>

          <button phx-click="close_result" class="w-full mt-5 bg-[#F1F2F6] text-[#2f3542] py-2.5 rounded-xl font-bold text-sm">
            ĐÓNG
          </button>
        </section>
      </div>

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
end
