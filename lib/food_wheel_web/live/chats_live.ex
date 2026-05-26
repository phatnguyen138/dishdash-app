defmodule FoodWheelWeb.ChatsLive do
  use FoodWheelWeb, :live_view
  alias Phoenix.LiveView.JS

  alias FoodWheel.AI
  alias FoodWheel.Accounts
  alias FoodWheel.Chat

  @impl true
  def mount(_params, session, socket) do
    current_user = current_user_from_session(session)

    {:ok,
     socket
     |> assign(:page_title, "Tin nhắn")
     |> assign(:active_tab, :chats)
     |> assign(:current_user, current_user)
     |> assign(:rooms, [])
     |> assign(:profiles, %{})
     |> assign(:active_room_id, nil)
     |> assign(:messages, [])
     |> assign(:message_text, "")
     |> assign(:suggestions, [])
     |> assign(:subscribed_room_ids, MapSet.new())
|> assign(:coords, coords_from_user(current_user))
      |> assign(:suggestion_location, "TP. Hồ Chí Minh")
      |> assign(:chat_error, nil)
      |> assign(:location_status, :pending)
      |> load_chat_state()}
  end

  @impl true
  def handle_info({:chat_event, %{chat_id: _chat_id}}, socket) do
    {:noreply,
     socket
     |> load_chat_state()
     |> load_messages_for_active_room()}
  end

  @impl true
  def handle_event("select_room", %{"id" => room_id}, socket) do
    {:noreply, socket |> assign(:active_room_id, room_id) |> load_messages_for_active_room()}
  end

  @impl true
  def handle_event("message_change", %{"message" => %{"text" => text}}, socket) do
    {:noreply, assign(socket, :message_text, text)}
  end

  @impl true
  def handle_event("send_text", _params, socket) do
    with true <- is_binary(socket.assigns.active_room_id),
         true <- String.trim(socket.assigns.message_text) != "",
         %{id: sender_id} <- socket.assigns.current_user,
         {:ok, _message} <-
           Chat.send_text_message(
             socket.assigns.active_room_id,
             sender_id,
             String.trim(socket.assigns.message_text)
           ) do
      {:noreply,
       socket
       |> assign(:message_text, "")
       |> assign(:chat_error, nil)
       |> load_chat_state()
       |> load_messages_for_active_room()}
    else
      _ -> {:noreply, assign(socket, :chat_error, "Không thể gửi tin nhắn.")}
    end
  end

  @impl true
  def handle_event(
        "suggestion_location_change",
        %{"suggestion" => %{"location" => location}},
        socket
      ) do
    {:noreply, assign(socket, :suggestion_location, location)}
  end

  @impl true
  def handle_event("load_suggestions", _params, socket) do
    room_summary =
      Enum.find(socket.assigns.rooms, fn item -> item.room.id == socket.assigns.active_room_id end)

    with %{other_user_id: other_user_id} <- room_summary,
         %{} = current_user <- socket.assigns.current_user,
         %{} = other_user <- Map.get(socket.assigns.profiles, other_user_id),
         {:ok, list} <-
           AI.suggestions_for_chat(
             socket.assigns.suggestion_location,
             current_user.last_food || "",
             other_user.last_food || "",
             socket.assigns.coords
           ) do
      {:noreply, socket |> assign(:suggestions, list) |> assign(:chat_error, nil)}
    else
      _ -> {:noreply, assign(socket, :chat_error, "Không thể tải gợi ý quán ngay lúc này.")}
    end
  end

  @impl true
  def handle_event("send_map", %{"name" => name, "url" => url}, socket) do
    with true <- is_binary(socket.assigns.active_room_id),
         %{id: sender_id} <- socket.assigns.current_user,
         {:ok, _message} <-
           Chat.send_map_message(socket.assigns.active_room_id, sender_id, name, url) do
      {:noreply,
       socket
       |> assign(:chat_error, nil)
       |> load_chat_state()
       |> load_messages_for_active_room()}
    else
      _ -> {:noreply, assign(socket, :chat_error, "Không thể gửi vị trí quán.")}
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
  def render(assigns) do
    ~H"""
    <div id="chats-page" phx-hook="Geolocation" class="min-h-screen bg-[#F1F2F6] text-[#2f3542] p-6 pb-24">
      <div class="flex items-start justify-between gap-3 mb-2">
        <h1 class="text-2xl font-black">Tin nhắn</h1>
        <div class="text-right">
          <p class="text-xs text-[#747d8c] truncate max-w-[150px]"><%= @current_user && (@current_user.display_name || @current_user.email || @current_user.google_uid) %></p>
          <a href="/auth/sign_out" class="text-xs text-[#FF4757] underline">Đăng xuất</a>
        </div>
      </div>
      <div :if={@location_status != :ok} class={location_status_class(@location_status)}>
        <span :if={@location_status == :pending}>📍 Đang xác định vị trí...</span>
        <span :if={@location_status == :denied}>📍 Vị trí bị từ chối — gợi ý quán sẽ dùng vị trí mặc định (TP.HCM).</span>
        <span :if={@location_status == :error}>📍 Không thể xác định vị trí, dùng mặc định (TP.HCM).</span>
      </div>
      <p class="text-sm text-[#747d8c] mb-6">Trò chuyện và chia sẻ quán ăn với người đã kết đôi.</p>

      <p :if={@chat_error} class="text-xs text-amber-600 mb-4"><%= @chat_error %></p>

      <section class="bg-white rounded-3xl p-5 shadow-sm mb-4 transition-all duration-300" phx-mounted={JS.transition({"ease-out duration-200", "opacity-0 translate-y-2", "opacity-100 translate-y-0"})}>
        <h2 class="font-bold mb-3">Cuộc hội thoại</h2>
        <div class="space-y-2">
          <button
            :for={item <- @rooms}
            phx-click="select_room"
            phx-value-id={item.room.id}
            class={[
              "w-full text-left rounded-xl px-3 py-2 transition-colors",
              if(item.room.id == @active_room_id,
                do: "bg-[#FF4757] text-white",
                else: "bg-[#F8F9FB] text-[#2f3542]"
              )
            ]}
          >
            <p class="font-semibold">
              <%= profile_name(@profiles, item.other_user_id) %>
            </p>
            <p class={if(item.room.id == @active_room_id, do: "text-white/80 text-xs", else: "text-[#747d8c] text-xs")}>
              <%= item.room.last_message || "Bắt đầu trò chuyện" %>
            </p>
          </button>
          <p :if={@rooms == []} class="text-sm text-[#747d8c]">Chưa có phòng chat nào.</p>
        </div>
      </section>

      <section class="bg-white rounded-3xl p-5 shadow-sm transition-all duration-300" phx-mounted={JS.transition({"ease-out duration-200", "opacity-0 translate-y-2", "opacity-100 translate-y-0"})}>
        <h2 class="font-bold mb-3">Tin nhắn</h2>

        <div class="space-y-2 mb-4 max-h-64 overflow-y-auto">
          <div
            :for={m <- @messages}
            class={[
              "rounded-xl px-3 py-2 text-sm",
              if(@current_user && m.sender_user_id == @current_user.id,
                do: "bg-[#FF4757] text-white ml-10",
                else: "bg-[#F8F9FB] text-[#2f3542] mr-10"
              )
            ]}
          >
            <p><%= m.text %></p>
            <a
              :if={m.type == :map and m.restaurant_url}
              href={m.restaurant_url}
              target="_blank"
              rel="noopener noreferrer"
              class={if(@current_user && m.sender_user_id == @current_user.id, do: "underline text-white", else: "underline text-[#FF4757]")}
            >
              Xem bản đồ
            </a>
          </div>
          <p :if={@messages == []} class="text-sm text-[#747d8c]">Chưa có tin nhắn trong phòng này.</p>
        </div>

        <.form for={%{}} as={:message} phx-change="message_change" phx-submit="send_text" class="flex gap-2 mb-5">
          <input
            type="text"
            name="message[text]"
            value={@message_text}
            placeholder="Nhắn gì đó..."
            class="flex-1 bg-[#F1F2F6] rounded-xl px-3 py-2 text-sm"
          />
          <button type="submit" class="bg-[#FF4757] text-white px-4 rounded-xl font-bold text-sm">Gửi</button>
        </.form>

        <div class="border-t pt-4">
          <h3 class="font-bold text-sm mb-2">Gợi ý quán bằng AI</h3>
          <.form for={%{}} as={:suggestion} phx-change="suggestion_location_change" class="flex gap-2 mb-2">
            <input
              type="text"
              name="suggestion[location]"
              value={@suggestion_location}
              placeholder="Khu vực..."
              class="flex-1 bg-[#F1F2F6] rounded-xl px-3 py-2 text-sm"
            />
            <button type="button" phx-click="load_suggestions" class="bg-[#2f3542] text-white px-4 rounded-xl font-bold text-sm">
              Tải gợi ý
            </button>
          </.form>

          <ul class="space-y-2 mt-2">
            <li :for={s <- @suggestions} class="bg-[#F8F9FB] rounded-xl px-3 py-2 flex items-center justify-between gap-2">
              <div class="min-w-0">
                <p class="text-sm font-semibold truncate"><%= s.name %></p>
                <p :if={s.address} class="text-xs text-[#747d8c] truncate"><%= s.address %></p>
                <p :if={s.reason} class="text-xs text-[#747d8c] mt-1 italic"><%= s.reason %></p>
              </div>
              <button
                phx-click="send_map"
                phx-value-name={s.name}
                phx-value-url={s.url || ""}
                class="bg-[#FF4757] text-white px-3 py-1.5 rounded-lg text-xs font-bold"
              >
                Gửi map
              </button>
            </li>
          </ul>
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

  defp load_chat_state(socket) do
    current_user = socket.assigns.current_user

    if current_user do
      rooms = Chat.list_user_rooms(current_user.id)

      active_room_id =
        case socket.assigns.active_room_id do
          nil ->
            rooms
            |> List.first()
            |> case do
              nil -> nil
              item -> item.room.id
            end

          current ->
            current
        end

      profiles =
        rooms
        |> Enum.map(& &1.other_user_id)
        |> Accounts.list_users_by_ids()
        |> Map.new(&{&1.id, &1})

      socket
      |> assign(:rooms, rooms)
      |> assign(:profiles, profiles)
      |> assign(:active_room_id, active_room_id)
      |> maybe_subscribe_rooms(rooms)
      |> load_messages_for_active_room()
    else
      socket
      |> assign(:rooms, [])
      |> assign(:profiles, %{})
      |> assign(:active_room_id, nil)
      |> assign(:messages, [])
      |> assign(:chat_error, "Chưa có current_user trong session.")
    end
  end

  defp load_messages_for_active_room(socket) do
    case socket.assigns.active_room_id do
      nil -> assign(socket, :messages, [])
      room_id -> assign(socket, :messages, Chat.list_room_messages(room_id))
    end
  end

  defp maybe_subscribe_rooms(socket, rooms) do
    if connected?(socket) do
      room_ids = Enum.map(rooms, & &1.room.id)

      {updated, _count} =
        Enum.reduce(room_ids, {socket.assigns.subscribed_room_ids, 0}, fn room_id, {set, count} ->
          if MapSet.member?(set, room_id) do
            {set, count}
          else
            _ = Chat.subscribe_room(room_id)
            {MapSet.put(set, room_id), count + 1}
          end
        end)

      assign(socket, :subscribed_room_ids, updated)
    else
      socket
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

  defp coords_from_user(nil), do: %{lat: 10.7769, lng: 106.7009}

  defp coords_from_user(%{lat: lat, lng: lng}) when not is_nil(lat) and not is_nil(lng) do
    %{
      lat: if(is_struct(lat, Decimal), do: Decimal.to_float(lat), else: lat),
      lng: if(is_struct(lng, Decimal), do: Decimal.to_float(lng), else: lng)
    }
  end

  defp coords_from_user(_), do: %{lat: 10.7769, lng: 106.7009}

  defp location_status_class(:denied),
    do: "mb-2 px-3 py-2 rounded-xl text-xs font-medium border bg-amber-50 text-amber-700 border-amber-200"

  defp location_status_class(_),
    do: "mb-2 px-3 py-2 rounded-xl text-xs font-medium border bg-blue-50 text-blue-600 border-blue-200"
end
