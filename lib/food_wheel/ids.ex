defmodule FoodWheel.Ids do
  @moduledoc """
  Deterministic IDs to preserve MVP behavior.
  """

  @spec match_id(String.t(), String.t()) :: String.t()
  def match_id(uid_a, uid_b) do
    [uid_a, uid_b]
    |> Enum.sort()
    |> Enum.join("_")
  end
end
