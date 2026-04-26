defmodule FoodWheel.Matching do
  import Ecto.Query, warn: false
  alias FoodWheel.Repo
  alias FoodWheel.Accounts.User
  alias FoodWheel.Chat
  alias FoodWheel.Ids
  alias FoodWheel.Matching.Match

  @type sectioned_matches :: %{
          incoming: [Match.t()],
          accepted: [Match.t()],
          outgoing: [Match.t()]
        }

  @default_radius_km 5.0

  @spec find_nearby_candidates(User.t(), String.t(), String.t(), map(), float()) ::
          [User.t()]
  def find_nearby_candidates(
        %User{} = current_user,
        winner_food,
        cuisine,
        %{lat: cur_lat, lng: cur_lng},
        radius_km \\ @default_radius_km
      ) do
    User
    |> where([u], u.id != ^current_user.id and u.last_cuisine == ^cuisine)
    |> where([u], not is_nil(u.lat) and not is_nil(u.lng))
    |> where(
      [u],
      fragment(
        "6371 * acos(
          cos(radians(?)) * cos(radians(?)) *
          cos(radians(?) - radians(?)) +
          sin(radians(?)) * sin(radians(?))
        ) <= ?",
        ^cur_lat,
        u.lat,
        u.lng,
        ^cur_lng,
        ^cur_lat,
        u.lat,
        ^radius_km
      )
    )
    |> order_by(
      [u],
      desc: fragment("CASE WHEN ? = ? THEN 1 ELSE 0 END", u.last_food, ^winner_food),
      desc: u.updated_at
    )
    |> Repo.all()
  end

  @spec request_match(User.t(), User.t(), String.t(), String.t()) ::
          {:ok, Match.t()} | {:error, Ecto.Changeset.t()}
  def request_match(%User{} = requester, %User{} = target, food, cuisine) do
    id = Ids.match_id(requester.google_uid, target.google_uid)

    attrs = %{
      id: id,
      user_a_id: requester.id,
      user_b_id: target.id,
      requested_by_user_id: requester.id,
      food: food,
      cuisine: cuisine,
      status: :pending
    }

    cond do
      requester.id == target.id ->
        {:error, :cannot_match_self}

      true ->
        case Repo.get(Match, id) do
          nil -> %Match{} |> Match.changeset(attrs) |> Repo.insert()
          existing -> {:ok, existing}
        end
    end
  end

  @spec accept_match(Match.t()) :: {:ok, Match.t()} | {:error, Ecto.Changeset.t()}
  def accept_match(%Match{} = match) do
    case match
         |> Match.changeset(%{status: :accepted})
         |> Repo.update() do
      {:ok, accepted} = result ->
        _ = Chat.ensure_room_for_match(accepted)
        result

      error ->
        error
    end
  end

  @spec unmatch(Match.t()) :: {:ok, Match.t()} | {:error, Ecto.Changeset.t()}
  def unmatch(%Match{} = match), do: Repo.delete(match)

  @spec list_user_matches(binary()) :: [Match.t()]
  def list_user_matches(user_id) do
    Match
    |> where([m], m.user_a_id == ^user_id or m.user_b_id == ^user_id)
    |> order_by([m], desc: m.updated_at)
    |> Repo.all()
  end

  @spec list_matches_by_section(binary()) :: sectioned_matches()
  def list_matches_by_section(user_id) do
    matches = list_user_matches(user_id)

    incoming =
      Enum.filter(matches, fn m ->
        m.status == :pending and m.requested_by_user_id != user_id
      end)

    outgoing =
      Enum.filter(matches, fn m ->
        m.status == :pending and m.requested_by_user_id == user_id
      end)

    accepted = Enum.filter(matches, &(&1.status == :accepted))

    %{incoming: incoming, accepted: accepted, outgoing: outgoing}
  end

  @spec list_candidate_users(User.t()) :: [User.t()]
  def list_candidate_users(%User{} = current_user) do
    matched_ids =
      list_user_matches(current_user.id)
      |> Enum.flat_map(&[&1.user_a_id, &1.user_b_id])
      |> Enum.uniq()

    User
    |> where([u], u.id != ^current_user.id)
    |> where([u], u.id not in ^matched_ids)
    |> order_by([u], desc: u.updated_at)
    |> limit(30)
    |> Repo.all()
  end

  @spec get_match(String.t()) :: Match.t() | nil
  def get_match(id), do: Repo.get(Match, id)

  @spec other_user_id(Match.t(), binary()) :: binary()
  def other_user_id(%Match{} = match, current_user_id) do
    if match.user_a_id == current_user_id, do: match.user_b_id, else: match.user_a_id
  end
end
