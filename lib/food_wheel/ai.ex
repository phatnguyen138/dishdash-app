defmodule FoodWheel.AI do
  alias FoodWheel.AI.GeminiClient
  alias FoodWheel.Places

  @type suggestion :: %{name: String.t(), url: String.t() | nil, address: String.t() | nil}

  @spec restaurants_for_spin_result(String.t(), %{lat: float(), lng: float()}) ::
          {:ok, [suggestion()]} | {:error, term()}
  def restaurants_for_spin_result(food_name, %{lat: lat, lng: lng}) do
    Places.search_restaurants(food_name, lat, lng)
  end

  @spec suggestions_for_chat(String.t(), String.t(), String.t(), %{lat: float(), lng: float()}) ::
          {:ok, [suggestion()]} | {:error, term()}
  def suggestions_for_chat(location_name, my_food, other_food, %{lat: lat, lng: lng}) do
    GeminiClient.chat_suggestions(location_name, my_food, other_food, lat, lng)
  end
end
