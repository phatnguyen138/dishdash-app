defmodule FoodWheel.AI do
  alias FoodWheel.AI.GeminiClient
  alias FoodWheel.Places

  @type spin_suggestion :: %{
          name: String.t(),
          url: String.t() | nil,
          address: String.t() | nil,
          place_id: String.t() | nil
        }

  @type chat_suggestion :: %{
          name: String.t(),
          url: String.t() | nil,
          address: String.t() | nil,
          place_id: String.t() | nil,
          reason: String.t()
        }

  @spec restaurants_for_spin_result(String.t(), %{lat: float(), lng: float()}) ::
          {:ok, [spin_suggestion()]} | {:error, term()}
  def restaurants_for_spin_result(food_name, %{lat: lat, lng: lng}) do
    Places.search_restaurants(food_name, lat, lng)
  end

  @spec suggestions_for_chat(String.t(), String.t(), String.t(), %{lat: float(), lng: float()}) ::
          {:ok, [chat_suggestion()]} | {:error, term()}
  def suggestions_for_chat(_location_name, my_food, other_food, %{lat: lat, lng: lng}) do
    query =
      if my_food == other_food or my_food == "",
        do: other_food,
        else: "#{my_food} và #{other_food}"

    with {:ok, restaurants} <- Places.search_restaurants(query, lat, lng),
         {:ok, reranked} <- rerank_if_results(restaurants, my_food, other_food) do
      {:ok, reranked}
    end
  end

  defp rerank_if_results([], _my_food, _other_food), do: {:ok, []}

  defp rerank_if_results(restaurants, my_food, other_food) do
    GeminiClient.rerank_restaurants(restaurants, my_food, other_food)
  end
end
