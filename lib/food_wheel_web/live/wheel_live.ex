defmodule FoodWheelWeb.WheelLive do
  use FoodWheelWeb, :live_view
  alias Phoenix.LiveView.JS

  alias FoodWheel.AI
  alias FoodWheel.Accounts
  alias FoodWheel.Matching
  alias FoodWheel.Wheel

  @impl true
  def mount(params, session, socket) do
    selected_cuisine = "Vietnamese"
    current_user = current_user_from_session(session)
    anonymous_mode = is_nil(current_user)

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
     |> assign(:rotation, 0)
     |> assign(:last_extra_degrees, nil)
     |> assign(:current_user, current_user)
     |> assign(:anonymous_mode, anonymous_mode)
     |> assign(:coords, coords_from_user(current_user))
     |> assign(:nearby_users, [])
     |> assign(:restaurants, [])
     |> assign(:ai_loading, false)
     |> assign(:pending_result, nil)
     |> assign(:spin_token, 0)
     |> assign(:spin_error, nil)
     |> assign(:location_status, :pending)}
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

      # Start AI fetch in background so the UI updates immediately
      lv_pid = self()

      Task.start(fn ->
        result =
          case AI.restaurants_for_spin_result(winner.name, coords) do
            {:ok, list} -> {:ai_result, list}
            {:error, reason} -> {:ai_error, reason}
          end

        send(lv_pid, result)
      end)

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
          {nil, [], nil}
        end

      new_spin_count = socket.assigns.spin_count + 1
      new_rotation = new_spin_count * 1800 + extra_degrees

      {:noreply,
       socket
       |> assign(:is_spinning, true)
       |> assign(:show_result, false)
       |> assign(:winner, nil)
       |> assign(:spin_count, new_spin_count)
       |> assign(:rotation, new_rotation)
       |> assign(:last_extra_degrees, extra_degrees)
       |> assign(:current_user, maybe_user)
       |> assign(:nearby_users, nearby_users)
       |> assign(:restaurants, [])
       |> assign(:ai_loading, true)
       |> assign(:pending_result, %{
         winner: winner,
         nearby_users: nearby_users,
         restaurants: []
       })
       |> assign(:spin_error, spin_error)
       |> schedule_spin_finish()}
    end
  end

  @impl true
  def handle_event("update_location", %{"lat" => lat, "lng" => lng}, socket) do
    current_user = socket.assigns.current_user

    if current_user do
      case Accounts.update_location(current_user, %{lat: lat, lng: lng}) do
        {:ok, updated_user} ->
          {:noreply,
           socket
           |> assign(:current_user, updated_user)
           |> assign(:coords, %{lat: lat, lng: lng})
           |> assign(:location_status, :ok)}

        {:error, _changeset} ->
          {:noreply, socket |> assign(:location_status, :ok)}
      end
    else
      {:noreply, socket |> assign(:coords, %{lat: lat, lng: lng}) |> assign(:location_status, :ok)}
    end
  end

  @impl true
  def handle_event("location_error", %{"reason" => reason}, socket) do
    status = if reason == "permission_denied", do: :denied, else: :error
    {:noreply, assign(socket, :location_status, status)}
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

  @impl true
  def handle_info({:ai_result, restaurants}, socket) do
    pending = socket.assigns.pending_result || %{winner: nil, nearby_users: [], restaurants: []}
    updated_pending = %{pending | restaurants: restaurants}

    {:noreply,
     socket
     |> assign(:restaurants, restaurants)
     |> assign(:ai_loading, false)
     |> assign(:pending_result, updated_pending)}
  end

  @impl true
  def handle_info({:ai_error, reason}, socket) do
    require Logger
    Logger.warning("Wheel spin AI error: #{inspect(reason)}")

    {:noreply,
     socket
     |> assign(:restaurants, [])
     |> assign(:ai_loading, false)}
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

  defp coords_from_user(nil), do: %{lat: 10.7769, lng: 106.7009}

  defp coords_from_user(%{lat: lat, lng: lng}) when not is_nil(lat) and not is_nil(lng) do
    %{
      lat: if(is_struct(lat, Decimal), do: Decimal.to_float(lat), else: lat),
      lng: if(is_struct(lng, Decimal), do: Decimal.to_float(lng), else: lng)
    }
  end

  defp coords_from_user(_), do: %{lat: 10.7769, lng: 106.7009}

  @impl true
  def render(assigns) do
    ~H"""
    <div id="wheel-page" phx-hook="Geolocation" class="min-h-screen bg-[#F1F2F6] text-[#2f3542] p-6 pb-24">
      <header class="mb-6">
        <div class="flex items-start justify-between gap-3">
          <div>
            <h1 class="text-2xl font-black">Hôm Nay Ăn Gì?</h1>
            <p class="text-sm text-[#747d8c]">Chọn nhóm món và quay vòng để chốt kèo.</p>
          </div>
          <div :if={@current_user} class="text-right">
            <p class="text-xs text-[#747d8c] truncate max-w-[150px]"><%= @current_user.display_name || @current_user.email || @current_user.google_uid %></p>
            <a href="/auth/sign_out" class="text-xs text-[#FF4757] underline">Đăng xuất</a>
          </div>
          <div :if={@anonymous_mode} class="text-right">
            <a href="/login" class="text-xs font-bold text-[#FF4757] underline">Đăng nhập</a>
            <p class="text-xs text-[#747d8c]">Để kết đôi & nhắn tin</p>
          </div>
        </div>
        <div :if={@location_status != :ok} class={location_status_class(@location_status)}>
          <span :if={@location_status == :pending}>📍 Đang xác định vị trí của bạn...</span>
          <span :if={@location_status == :denied}>📍 Vị trí bị từ chối — gợi ý quán sẽ dùng vị trí mặc định (TP.HCM). Hãy cho phép truy cập vị trí trong trình duyệt.</span>
          <span :if={@location_status == :error}>📍 Không thể xác định vị trí, dùng mặc định (TP.HCM).</span>
        </div>
        <div :if={@location_status == :ok} class="mt-2 px-3 py-1.5 rounded-xl text-xs font-medium bg-green-50 text-green-600 border border-green-200">
          📍 Vị trí đã xác định — gợi ý quán gần bạn (bán kính 3km)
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

      <section class="flex flex-col items-center justify-center py-4">
        <div class="relative w-80 h-80 drop-shadow-2xl">
          <%!-- Pointer --%>
          <div class="absolute -top-6 left-1/2 -translate-x-1/2 z-30">
            <div
              class="w-10 h-10 bg-[#FF4757] shadow-xl"
              style="clip-path: polygon(50% 100%, 0 0, 100% 0);"
            />
          </div>

          <%!-- Wheel --%>
          <div
            class="w-full h-full rounded-full border-[10px] border-white shadow-[0_0_60px_rgba(0,0,0,0.2)] overflow-hidden relative"
            style={"background: #{conic_gradient(@items)}; transform: rotate(#{@rotation}deg); transition: transform 4s cubic-bezier(0.15, 0, 0.15, 1);"}
          >
            <%!-- Labels - each rotated to center of its segment, counter-rotating during spin --%>
            <div
              :for={{item, index} <- Enum.with_index(@items)}
              class="absolute top-0 left-1/2 h-1/2 w-[140px] -ml-[70px] origin-bottom flex flex-col items-center pt-14"
              style={"transform: rotate(#{label_rotation(index)}deg);"}
            >
              <div
                class="w-full flex flex-col items-center justify-center"
                style={"transform: rotate(#{-label_rotation(index) - @rotation}deg); transition: transform 4s cubic-bezier(0.15, 0, 0.15, 1);"}
              >
                <span class="text-[13px] font-black text-white uppercase tracking-tighter text-center px-1 leading-none drop-shadow-lg select-none whitespace-nowrap">
                  <%= item.name %>
                </span>
              </div>
            </div>
          </div>

          <%!-- Center GO Button --%>
          <button
            phx-click="spin"
            disabled={@is_spinning}
            class={[
              "absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-20 h-20 bg-white rounded-full shadow-2xl z-20 flex items-center justify-center border-4 border-[#F1F2F6] active:scale-90 transition-transform duration-150",
              if(@is_spinning, do: "opacity-80 scale-100 cursor-default", else: "cursor-pointer")
            ]}
          >
            <div class="w-14 h-14 bg-gradient-to-br from-[#FF4757] to-[#ffa502] rounded-full flex items-center justify-center text-white font-black text-lg shadow-inner">
              <%= if @is_spinning, do: "...", else: "GO" %>
            </div>
          </button>
        </div>
      </section>

      <div :if={@show_result and @winner} class="fixed inset-0 z-40" phx-mounted={JS.transition({"ease-out duration-200", "opacity-0", "opacity-100"})}>
        <button phx-click="close_result" class="absolute inset-0 bg-black/40 transition-opacity duration-200"></button>

        <section class="absolute bottom-0 left-0 right-0 bg-white rounded-t-[36px] p-6 z-50 max-h-[88vh] overflow-y-auto shadow-2xl transition-all duration-300" phx-mounted={JS.transition({"ease-out duration-300", "opacity-0 translate-y-6", "opacity-100 translate-y-0"})}>
          <div class="w-12 h-1.5 bg-[#ddd] rounded-full mx-auto mb-4"></div>

          <h3 class="text-2xl font-bold text-[#FF4757] text-center">Chốt món: <%= @winner.name %></h3>
          <p class="text-sm text-[#747d8c] mt-1 text-center">Quán ngon & bạn cùng ăn gần đây</p>

          <p :if={@spin_error} class="text-xs text-amber-600 mt-3"><%= @spin_error %></p>

          <div :if={@current_user} class="mt-5">
            <h4 class="font-bold text-sm mb-2">Người gần bạn cùng gu (<%= length(@nearby_users) %>)</h4>
            <ul class="space-y-1 text-sm text-[#747d8c]">
              <li :for={u <- @nearby_users}>
                <span class="font-semibold text-[#2f3542]"><%= u.display_name || u.email || u.google_uid %></span>
                - <%= u.last_food || "(chưa có món)" %>
              </li>
            </ul>
          </div>

          <div :if={@anonymous_mode} class="mt-5 bg-[#FFF5F5] rounded-xl p-4 text-center">
            <p class="text-sm font-semibold text-[#2f3542]">Muốn tìm bạn ăn cùng?</p>
            <p class="text-xs text-[#747d8c] mt-1">Đăng nhập để kết đôi với người cùng gu ăn uống.</p>
            <a href="/login" class="inline-block mt-3 bg-[#FF4757] text-white font-bold text-sm px-6 py-2 rounded-xl">Đăng nhập ngay</a>
          </div>

          <div class="mt-5">
            <h4 class="font-bold text-sm mb-2">Gợi ý quán</h4>
            <div :if={@ai_loading} class="flex items-center gap-2 text-sm text-[#747d8c]">
              <span class="inline-block w-4 h-4 border-2 border-[#FF4757] border-t-transparent rounded-full animate-spin"></span>
              <span>Đang tìm quán ngon...</span>
            </div>
            <ul :if={!@ai_loading} class="space-y-1 text-sm text-[#747d8c]">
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
            <p :if={!@ai_loading and @restaurants == []} class="text-sm text-[#747d8c]">Không tìm thấy quán phù hợp.</p>
          </div>

          <button phx-click="close_result" class="w-full mt-5 bg-[#F1F2F6] text-[#2f3542] py-2.5 rounded-xl font-bold text-sm">
            ĐÓNG
          </button>
        </section>
      </div>

      <nav class="fixed bottom-0 left-0 right-0 bg-white border-t border-[#ececec] z-30">
        <div class="max-w-md mx-auto grid grid-cols-4">
          <a href="/" class={tab_class(@active_tab == :wheel)}>Vòng quay</a>
          <a :if={@current_user} href="/matches" class={tab_class(@active_tab == :matches)}>Kết đôi</a>
          <a :if={@anonymous_mode} href="/login" class={tab_class(false)}>Kết đôi 🔒</a>
          <a :if={@current_user} href="/chats" class={tab_class(@active_tab == :chats)}>Tin nhắn</a>
          <a :if={@anonymous_mode} href="/login" class={tab_class(false)}>Tin nhắn 🔒</a>
          <a :if={@current_user} href="/journal" class={tab_class(@active_tab == :journal)}>Nhật ký</a>
          <a :if={@anonymous_mode} href="/login" class={tab_class(false)}>Nhật ký 🔒</a>
        </div>
      </nav>

    </div>
    """
  end

  defp conic_gradient(items) do
    segments =
      items
      |> Enum.with_index()
      |> Enum.map(fn {item, index} ->
        start_deg = index * 60
        end_deg = start_deg + 60
        "#{item.color} #{start_deg}deg #{end_deg}deg"
      end)
      |> Enum.join(", ")

    "conic-gradient(from -30deg, #{segments})"
  end

  defp label_rotation(index), do: index * 60 + 3

  defp tab_class(true),
    do: "text-center py-3 text-xs font-black text-[#FF4757]"

  defp tab_class(false),
    do: "text-center py-3 text-xs font-bold text-[#747d8c]"

  defp location_status_class(:denied),
    do: "mt-2 px-3 py-2 rounded-xl text-xs font-medium border bg-amber-50 text-amber-700 border-amber-200"

  defp location_status_class(_),
    do: "mt-2 px-3 py-2 rounded-xl text-xs font-medium border bg-blue-50 text-blue-600 border-blue-200"
end
