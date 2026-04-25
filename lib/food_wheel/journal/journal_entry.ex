defmodule FoodWheel.Journal.JournalEntry do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "journal_entries" do
    field(:restaurant_name, :string)
    field(:food_name, :string)
    field(:photo_url, :string)
    field(:rating, :integer)
    field(:notes, :string)
    field(:match_name, :string)

    belongs_to(:user, FoodWheel.Accounts.User)

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(entry, attrs) do
    entry
    |> cast(attrs, [
      :user_id,
      :restaurant_name,
      :food_name,
      :photo_url,
      :rating,
      :notes,
      :match_name
    ])
    |> validate_required([:user_id, :restaurant_name, :food_name, :rating])
    |> validate_number(:rating, greater_than_or_equal_to: 1, less_than_or_equal_to: 5)
    |> foreign_key_constraint(:user_id)
  end
end
