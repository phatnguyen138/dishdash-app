defmodule FoodWheel.Accounts do
  import Ecto.Query, warn: false
  alias FoodWheel.Repo
  alias FoodWheel.Accounts.User

  @spec get_user(binary()) :: User.t() | nil
  def get_user(id), do: Repo.get(User, id)

  @spec get_user_by_google_uid(String.t()) :: User.t() | nil
  def get_user_by_google_uid(google_uid) do
    Repo.get_by(User, google_uid: google_uid)
  end

  @spec list_users_by_ids([binary()]) :: [User.t()]
  def list_users_by_ids(ids) when is_list(ids) do
    User
    |> where([u], u.id in ^ids)
    |> Repo.all()
  end

  @spec upsert_google_user(map()) :: {:ok, User.t()} | {:error, Ecto.Changeset.t()}
  def upsert_google_user(attrs) do
    attrs = normalize_google_attrs(attrs)
    google_uid = Map.get(attrs, "google_uid") || Map.get(attrs, :google_uid)

    case get_user_by_google_uid(google_uid) do
      nil -> %User{} |> User.changeset(attrs) |> Repo.insert()
      user -> user |> User.changeset(attrs) |> Repo.update()
    end
  end

  @spec google_user_from_auth(map()) :: map()
  def google_user_from_auth(%{uid: uid, info: info}) do
    %{
      google_uid: uid,
      email: Map.get(info, :email),
      display_name: Map.get(info, :name) || Map.get(info, :nickname),
      photo_url: Map.get(info, :image)
    }
  end

  def google_user_from_auth(%{"uid" => uid, "info" => info}) when is_map(info) do
    %{
      google_uid: uid,
      email: Map.get(info, "email"),
      display_name: Map.get(info, "name") || Map.get(info, "nickname"),
      photo_url: Map.get(info, "image")
    }
  end

  def google_user_from_auth(_), do: %{}

  @spec update_last_food(User.t(), String.t(), String.t()) ::
          {:ok, User.t()} | {:error, Ecto.Changeset.t()}
  def update_last_food(%User{} = user, food, cuisine) do
    user
    |> User.changeset(%{last_food: food, last_cuisine: cuisine})
    |> Repo.update()
  end

  @spec update_location(User.t(), map()) :: {:ok, User.t()} | {:error, Ecto.Changeset.t()}
  def update_location(%User{} = user, %{lat: lat, lng: lng}) do
    user
    |> User.changeset(%{lat: lat, lng: lng})
    |> Repo.update()
  end

  defp normalize_google_attrs(attrs) when is_map(attrs) do
    if Map.has_key?(attrs, :uid) or Map.has_key?(attrs, "uid") do
      attrs
      |> google_user_from_auth()
      |> Map.merge(%{
        lat: Map.get(attrs, :lat) || Map.get(attrs, "lat"),
        lng: Map.get(attrs, :lng) || Map.get(attrs, "lng"),
        last_food: Map.get(attrs, :last_food) || Map.get(attrs, "last_food"),
        last_cuisine: Map.get(attrs, :last_cuisine) || Map.get(attrs, "last_cuisine")
      })
      |> Enum.reject(fn {_k, v} -> is_nil(v) end)
      |> Map.new()
    else
      attrs
    end
  end
end
