defmodule FoodWheel.Chat.ChatRoom do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :string, autogenerate: false}
  @foreign_key_type :binary_id

  schema "chats" do
    field(:last_message, :string)

    has_many(:messages, FoodWheel.Chat.Message, foreign_key: :chat_id)

    timestamps(type: :utc_datetime_usec, updated_at: :updated_at, inserted_at: false)
  end

  def changeset(chat, attrs) do
    chat
    |> cast(attrs, [:id, :last_message, :updated_at])
    |> validate_required([:id])
  end
end
