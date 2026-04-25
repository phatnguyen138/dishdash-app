defmodule FoodWheel.Chat do
  import Ecto.Query, warn: false
  alias FoodWheel.Repo
  alias FoodWheel.Chat.{ChatRoom, Message}
  alias FoodWheel.Matching.Match

  @type room_summary :: %{
          room: ChatRoom.t(),
          match: Match.t(),
          other_user_id: binary()
        }

  @spec list_user_rooms(binary()) :: [room_summary()]
  def list_user_rooms(user_id) do
    Match
    |> where([m], m.status == :accepted and (m.user_a_id == ^user_id or m.user_b_id == ^user_id))
    |> Repo.all()
    |> Enum.map(fn match ->
      room = ensure_room!(match)

      %{
        room: room,
        match: match,
        other_user_id: if(match.user_a_id == user_id, do: match.user_b_id, else: match.user_a_id)
      }
    end)
    |> Enum.sort_by(
      fn %{room: room} ->
        case room.updated_at do
          nil -> 0
          value -> DateTime.to_unix(value, :microsecond)
        end
      end,
      :desc
    )
  end

  @spec ensure_room_for_match(Match.t()) :: {:ok, ChatRoom.t()} | {:error, Ecto.Changeset.t()}
  def ensure_room_for_match(%Match{id: match_id}) do
    case Repo.get(ChatRoom, match_id) do
      nil ->
        %ChatRoom{}
        |> ChatRoom.changeset(%{
          id: match_id,
          last_message: "Match accepted! Say hi!",
          updated_at: DateTime.utc_now()
        })
        |> Repo.insert()

      room ->
        {:ok, room}
    end
  end

  @spec list_room_messages(String.t()) :: [Message.t()]
  def list_room_messages(chat_id) do
    Message
    |> where([m], m.chat_id == ^chat_id)
    |> order_by([m], asc: m.inserted_at)
    |> Repo.all()
  end

  @spec send_text_message(String.t(), binary(), String.t()) ::
          {:ok, Message.t()} | {:error, Ecto.Changeset.t()}
  def send_text_message(chat_id, sender_user_id, text) do
    case Repo.transaction(fn ->
           with {:ok, msg} <-
                  %Message{}
                  |> Message.changeset(%{
                    chat_id: chat_id,
                    sender_user_id: sender_user_id,
                    type: :text,
                    text: text
                  })
                  |> Repo.insert(),
                {:ok, _room} <- update_room_last_message(chat_id, text) do
             msg
           else
             {:error, reason} -> Repo.rollback(reason)
           end
         end) do
      {:ok, msg} = result ->
        broadcast_chat_event(chat_id, :message_created, msg)
        result

      error ->
        error
    end
  end

  @spec send_map_message(String.t(), binary(), String.t(), String.t()) ::
          {:ok, Message.t()} | {:error, Ecto.Changeset.t()}
  def send_map_message(chat_id, sender_user_id, restaurant_name, restaurant_url) do
    text = "📍 Đã chia sẻ vị trí: #{restaurant_name}"

    case Repo.transaction(fn ->
           with {:ok, msg} <-
                  %Message{}
                  |> Message.changeset(%{
                    chat_id: chat_id,
                    sender_user_id: sender_user_id,
                    type: :map,
                    text: text,
                    restaurant_name: restaurant_name,
                    restaurant_url: restaurant_url
                  })
                  |> Repo.insert(),
                {:ok, _room} <- update_room_last_message(chat_id, "📍 #{restaurant_name}") do
             msg
           else
             {:error, reason} -> Repo.rollback(reason)
           end
         end) do
      {:ok, msg} = result ->
        broadcast_chat_event(chat_id, :message_created, msg)
        result

      error ->
        error
    end
  end

  @spec subscribe_room(String.t()) :: :ok | {:error, term()}
  def subscribe_room(chat_id) do
    Phoenix.PubSub.subscribe(FoodWheel.PubSub, room_topic(chat_id))
  end

  @spec room_topic(String.t()) :: String.t()
  def room_topic(chat_id), do: "chat:" <> chat_id

  defp update_room_last_message(chat_id, last_message) do
    case Repo.get(ChatRoom, chat_id) do
      nil ->
        %ChatRoom{}
        |> ChatRoom.changeset(%{
          id: chat_id,
          last_message: last_message,
          updated_at: DateTime.utc_now()
        })
        |> Repo.insert()

      room ->
        room
        |> ChatRoom.changeset(%{last_message: last_message, updated_at: DateTime.utc_now()})
        |> Repo.update()
    end
  end

  defp ensure_room!(%Match{} = match) do
    case ensure_room_for_match(match) do
      {:ok, room} -> room
      {:error, _changeset} -> Repo.get(ChatRoom, match.id)
    end
  end

  defp broadcast_chat_event(chat_id, event, %Message{} = msg) do
    Phoenix.PubSub.broadcast(
      FoodWheel.PubSub,
      room_topic(chat_id),
      {:chat_event,
       %{
         event: event,
         chat_id: chat_id,
         message_id: msg.id,
         sender_user_id: msg.sender_user_id
       }}
    )
  end
end
