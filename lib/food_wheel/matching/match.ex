defmodule FoodWheel.Matching.Match do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :string, autogenerate: false}
  @foreign_key_type :binary_id

  schema "matches" do
    field(:food, :string)
    field(:cuisine, :string)
    field(:status, Ecto.Enum, values: [:pending, :accepted])

    belongs_to(:user_a, FoodWheel.Accounts.User)
    belongs_to(:user_b, FoodWheel.Accounts.User)
    belongs_to(:requested_by_user, FoodWheel.Accounts.User)

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(match, attrs) do
    match
    |> cast(attrs, [:id, :user_a_id, :user_b_id, :requested_by_user_id, :food, :cuisine, :status])
    |> validate_required([
      :id,
      :user_a_id,
      :user_b_id,
      :requested_by_user_id,
      :food,
      :cuisine,
      :status
    ])
    |> foreign_key_constraint(:user_a_id)
    |> foreign_key_constraint(:user_b_id)
    |> foreign_key_constraint(:requested_by_user_id)
  end
end
