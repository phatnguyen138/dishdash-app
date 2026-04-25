defmodule FoodWheelWeb.JournalLive do
  use FoodWheelWeb, :live_view
  alias Phoenix.LiveView.JS

  alias FoodWheel.Accounts
  alias FoodWheel.Journal

  @impl true
  def mount(_params, session, socket) do
    current_user = current_user_from_session(session)

    {:ok,
     socket
     |> assign(:page_title, "Nhật ký")
     |> assign(:active_tab, :journal)
     |> assign(:current_user, current_user)
     |> assign(:entries, [])
     |> assign(:journal_error, nil)
     |> assign(:show_add_modal, false)
     |> assign(:form, default_form())
     |> load_entries()}
  end

  @impl true
  def handle_event("open_add_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_add_modal, true)
     |> assign(:journal_error, nil)
     |> assign(:form, default_form())}
  end

  @impl true
  def handle_event("close_add_modal", _params, socket) do
    {:noreply, assign(socket, :show_add_modal, false)}
  end

  @impl true
  def handle_event("form_change", %{"entry" => params}, socket) do
    {:noreply, assign(socket, :form, normalize_form(params))}
  end

  @impl true
  def handle_event("set_rating", %{"value" => value}, socket) do
    rating =
      case Integer.parse(value) do
        {number, _} -> max(1, min(5, number))
        :error -> socket.assigns.form.rating
      end

    {:noreply, assign(socket, :form, %{socket.assigns.form | rating: rating})}
  end

  @impl true
  def handle_event("save", _params, socket) do
    with %{} = user <- socket.assigns.current_user,
         attrs <- form_to_attrs(socket.assigns.form, user.id),
         {:ok, _entry} <- Journal.create_entry(attrs) do
      {:noreply,
       socket
       |> assign(:journal_error, nil)
       |> assign(:show_add_modal, false)
       |> assign(:form, default_form())
       |> load_entries()}
    else
      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, :journal_error, format_changeset_errors(changeset))}

      _ ->
        {:noreply, assign(socket, :journal_error, "Không thể lưu kỷ niệm.")}
    end
  end

  @impl true
  def handle_event("delete", %{"id" => entry_id}, socket) do
    with %{} = user <- socket.assigns.current_user,
         {:ok, _deleted} <- Journal.delete_entry_for_user(entry_id, user.id) do
      {:noreply, socket |> assign(:journal_error, nil) |> load_entries()}
    else
      {:error, :not_found} ->
        {:noreply, assign(socket, :journal_error, "Không tìm thấy mục nhật ký.")}

      {:error, :forbidden} ->
        {:noreply, assign(socket, :journal_error, "Bạn không có quyền xóa mục này.")}

      _ ->
        {:noreply, assign(socket, :journal_error, "Không thể xóa mục nhật ký.")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-[#F1F2F6] text-[#2f3542] p-6 pb-24">
      <div class="flex items-start justify-between gap-3 mb-2">
        <h1 class="text-2xl font-black">Nhật ký ăn uống</h1>
        <div class="text-right">
          <p class="text-xs text-[#747d8c] truncate max-w-[150px]"><%= @current_user && (@current_user.display_name || @current_user.email || @current_user.google_uid) %></p>
          <a href="/auth/sign_out" class="text-xs text-[#FF4757] underline">Đăng xuất</a>
        </div>
      </div>
      <p class="text-sm text-[#747d8c] mb-6">Ghi lại những bữa ăn đáng nhớ của bạn.</p>

      <button phx-click="open_add_modal" class="w-full bg-[#FF4757] text-white py-3 rounded-2xl font-bold text-sm mb-4">
        THÊM KỶ NIỆM
      </button>

      <p :if={@journal_error} class="text-xs text-amber-600 mb-4"><%= @journal_error %></p>

      <section class="bg-white rounded-3xl p-5 shadow-sm transition-all duration-300" phx-mounted={JS.transition({"ease-out duration-200", "opacity-0 translate-y-2", "opacity-100 translate-y-0"})}>
        <h2 class="font-bold mb-3">Kỷ niệm gần đây</h2>

        <div class="space-y-3">
          <article :for={e <- @entries} class="bg-[#F8F9FB] rounded-xl p-3">
            <div class="flex items-start justify-between gap-3">
              <div>
                <h3 class="font-bold text-sm"><%= e.restaurant_name %></h3>
                <p class="text-sm text-[#FF4757]">Món: <%= e.food_name %></p>
                <p class="text-xs text-[#747d8c]">Đánh giá: <%= e.rating %>/5</p>
                <p :if={e.match_name} class="text-xs text-[#747d8c]">Đi cùng: <%= e.match_name %></p>
                <p :if={e.notes} class="text-xs text-[#747d8c] italic mt-1">"<%= e.notes %>"</p>
                <a
                  :if={e.photo_url}
                  href={e.photo_url}
                  target="_blank"
                  rel="noopener noreferrer"
                  class="text-xs text-[#FF4757] underline"
                >
                  Xem ảnh
                </a>
              </div>

              <button phx-click="delete" phx-value-id={e.id} class="bg-[#FF4757] text-white px-2.5 py-1 rounded-lg text-xs font-bold">
                XÓA
              </button>
            </div>
          </article>

          <p :if={@entries == []} class="text-sm text-[#747d8c]">Bạn chưa có kỷ niệm nào.</p>
        </div>
      </section>

      <div :if={@show_add_modal} class="fixed inset-0 z-40" phx-mounted={JS.transition({"ease-out duration-200", "opacity-0", "opacity-100"})}>
        <button phx-click="close_add_modal" class="absolute inset-0 bg-black/40"></button>

        <div class="absolute bottom-0 left-0 right-0 bg-white rounded-t-[32px] p-5 z-50 max-h-[90vh] overflow-y-auto shadow-2xl transition-all duration-300" phx-mounted={JS.transition({"ease-out duration-300", "opacity-0 translate-y-6", "opacity-100 translate-y-0"})}>
          <div class="w-12 h-1.5 bg-[#ddd] rounded-full mx-auto mb-4"></div>
          <h2 class="font-bold mb-3 text-center">Thêm kỷ niệm mới</h2>

          <.form for={%{}} as={:entry} phx-change="form_change" phx-submit="save" class="space-y-3">
            <input type="text" name="entry[restaurant_name]" value={@form.restaurant_name} placeholder="Tên quán *" class="w-full bg-[#F1F2F6] rounded-xl px-3 py-2 text-sm" />
            <input type="text" name="entry[food_name]" value={@form.food_name} placeholder="Món đã ăn *" class="w-full bg-[#F1F2F6] rounded-xl px-3 py-2 text-sm" />
            <input type="text" name="entry[photo_url]" value={@form.photo_url} placeholder="Photo URL (camera/upload tạm thời)" class="w-full bg-[#F1F2F6] rounded-xl px-3 py-2 text-sm" />

            <div>
              <p class="text-xs text-[#747d8c] mb-1">Đánh giá *</p>
              <div class="flex gap-2">
                <button
                  :for={star <- 1..5}
                  type="button"
                  phx-click="set_rating"
                  phx-value-value={star}
                  class={[
                    "w-8 h-8 rounded-full text-xs font-bold",
                    if(@form.rating >= star, do: "bg-[#FF4757] text-white", else: "bg-[#F1F2F6] text-[#747d8c]")
                  ]}
                >
                  <%= star %>
                </button>
              </div>
            </div>

            <input type="text" name="entry[match_name]" value={@form.match_name} placeholder="Đi cùng ai" class="w-full bg-[#F1F2F6] rounded-xl px-3 py-2 text-sm" />
            <textarea name="entry[notes]" rows="2" placeholder="Ghi chú" class="w-full bg-[#F1F2F6] rounded-xl px-3 py-2 text-sm"><%= @form.notes %></textarea>

            <div class="flex gap-2 pt-1">
              <button type="button" phx-click="close_add_modal" class="flex-1 bg-[#F1F2F6] text-[#2f3542] py-2.5 rounded-xl font-bold text-sm">
                HỦY
              </button>
              <button type="submit" class="flex-1 bg-[#FF4757] text-white py-2.5 rounded-xl font-bold text-sm">
                LƯU
              </button>
            </div>
          </.form>
        </div>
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

  defp load_entries(socket) do
    case socket.assigns.current_user do
      nil -> assign(socket, :entries, [])
      user -> assign(socket, :entries, Journal.list_user_entries(user.id))
    end
  end

  defp default_form do
    %{
      restaurant_name: "",
      food_name: "",
      photo_url: "",
      rating: 5,
      notes: "",
      match_name: ""
    }
  end

  defp normalize_form(params) do
    %{
      restaurant_name: Map.get(params, "restaurant_name", ""),
      food_name: Map.get(params, "food_name", ""),
      photo_url: Map.get(params, "photo_url", ""),
      rating: parse_rating(Map.get(params, "rating", "5")),
      notes: Map.get(params, "notes", ""),
      match_name: Map.get(params, "match_name", "")
    }
  end

  defp parse_rating(value) when is_integer(value), do: max(1, min(5, value))

  defp parse_rating(value) do
    case Integer.parse(to_string(value)) do
      {number, _} -> max(1, min(5, number))
      :error -> 5
    end
  end

  defp form_to_attrs(form, user_id) do
    %{
      user_id: user_id,
      restaurant_name: String.trim(form.restaurant_name),
      food_name: String.trim(form.food_name),
      photo_url: blank_to_nil(form.photo_url),
      rating: parse_rating(form.rating),
      notes: blank_to_nil(form.notes),
      match_name: blank_to_nil(form.match_name)
    }
  end

  defp blank_to_nil(value) do
    trimmed = value |> to_string() |> String.trim()
    if trimmed == "", do: nil, else: trimmed
  end

  defp format_changeset_errors(changeset) do
    changeset.errors
    |> Enum.map(fn {field, {msg, _opts}} -> "#{field} #{msg}" end)
    |> Enum.join(", ")
  end

  defp current_user_from_session(session) do
    cond do
      is_binary(session["user_id"]) -> Accounts.get_user(session["user_id"])
      is_binary(session["current_user_id"]) -> Accounts.get_user(session["current_user_id"])
      true -> nil
    end
  end
end
