defmodule FoodWheel.Journal do
  import Ecto.Query, warn: false
  alias FoodWheel.Repo
  alias FoodWheel.Journal.JournalEntry

  @spec get_entry(binary()) :: JournalEntry.t() | nil
  def get_entry(id), do: Repo.get(JournalEntry, id)

  @spec list_user_entries(binary()) :: [JournalEntry.t()]
  def list_user_entries(user_id) do
    JournalEntry
    |> where([e], e.user_id == ^user_id)
    |> order_by([e], desc: e.inserted_at)
    |> Repo.all()
  end

  @spec create_entry(map()) :: {:ok, JournalEntry.t()} | {:error, Ecto.Changeset.t()}
  def create_entry(attrs) do
    %JournalEntry{}
    |> JournalEntry.changeset(attrs)
    |> Repo.insert()
  end

  @spec delete_entry(JournalEntry.t()) :: {:ok, JournalEntry.t()} | {:error, Ecto.Changeset.t()}
  def delete_entry(%JournalEntry{} = entry), do: Repo.delete(entry)

  @spec delete_entry_for_user(binary(), binary()) ::
          {:ok, JournalEntry.t()} | {:error, :not_found | :forbidden | Ecto.Changeset.t()}
  def delete_entry_for_user(entry_id, user_id) do
    case get_entry(entry_id) do
      nil ->
        {:error, :not_found}

      %JournalEntry{user_id: ^user_id} = entry ->
        delete_entry(entry)

      %JournalEntry{} ->
        {:error, :forbidden}
    end
  end
end
