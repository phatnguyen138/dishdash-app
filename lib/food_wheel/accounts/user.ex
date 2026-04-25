defmodule FoodWheel.Accounts.User do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "users" do
    field(:google_uid, :string)
    field(:email, :string)
    field(:display_name, :string)
    field(:photo_url, :string)
    field(:lat, :decimal)
    field(:lng, :decimal)
    field(:last_food, :string)
    field(:last_cuisine, :string)

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(user, attrs) do
    user
    |> cast(attrs, [
      :google_uid,
      :email,
      :display_name,
      :photo_url,
      :lat,
      :lng,
      :last_food,
      :last_cuisine
    ])
    |> validate_required([:google_uid])
    |> unique_constraint(:google_uid)
  end
end
