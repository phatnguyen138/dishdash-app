defmodule FoodWheel.Chat.Message do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "messages" do
    field(:type, Ecto.Enum, values: [:text, :map])
    field(:text, :string)
    field(:restaurant_name, :string)
    field(:restaurant_url, :string)

    belongs_to(:chat, FoodWheel.Chat.ChatRoom, type: :string)
    belongs_to(:sender_user, FoodWheel.Accounts.User)

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(message, attrs) do
    message
    |> cast(attrs, [:chat_id, :sender_user_id, :type, :text, :restaurant_name, :restaurant_url])
    |> validate_required([:chat_id, :sender_user_id, :type, :text])
  end
end
