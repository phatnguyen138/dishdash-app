defmodule FoodWheel.Places do
  @moduledoc "Goong.io API client for restaurant lookups using V2 endpoints."

  require Logger

  # V2 Autocomplete endpoint with distance_meters support
  @autocomplete_endpoint "https://rsapi.goong.io/v2/place/autocomplete"
  @detail_endpoint "https://rsapi.goong.io/v2/place/detail"
  @max_results 6
  # 3 km radius — users don't want to go far for food
  @default_radius 3

  # Place types that represent food/drink establishments
  @restaurant_types ~w(restaurant cafe bakery meal_delivery meal_takeaway food)

  @type suggestion :: %{
          name: String.t(),
          url: String.t() | nil,
          address: String.t() | nil,
          place_id: String.t() | nil
        }

  @spec search_restaurants(String.t(), float(), float()) ::
          {:ok, [suggestion()]} | {:error, term()}
  def search_restaurants(food_name, lat, lng) do
    api_key = api_key()

    if is_binary(api_key) and api_key != "" do
      result =
        case autocomplete(food_name, api_key, lat, lng) do
          {:ok, []} ->
            {:ok, []}

          {:ok, entries} ->
            # Filter to only restaurant/food places, then fetch details
            filtered = filter_restaurant_entries(entries)
            fetch_details(filtered, api_key)

          {:error, reason} ->
            {:error, reason}
        end

      case result do
        {:error, {:goong_http_error, status, body}} ->
          Logger.error("Goong API HTTP error: status=#{status}, body=#{body}")

        {:error, reason} ->
          Logger.error("Goong API error: #{inspect(reason)}")

        _ ->
          :ok
      end

      result
    else
      {:error, :missing_goong_api_key}
    end
  end

  # Filter autocomplete results to only include restaurant/food types.
  # Entries with empty types list are kept (Goong sometimes omits types).
  # Results are already sorted by distance from the origin parameter.
  defp filter_restaurant_entries(entries) do
    entries
    |> Enum.filter(fn entry ->
      types = Map.get(entry, :types, [])
      # Keep if types list is empty (Goong sometimes omits) or contains a restaurant type
      types == [] or Enum.any?(types, &(&1 in @restaurant_types))
    end)
    |> Enum.take(@max_results)
  end

  defp autocomplete(food_name, api_key, lat, lng) do
    # Use Vietnamese food-related keywords for better local results
    query = build_search_query(food_name)
    location = "#{lat},#{lng}"
    # origin sorts results by distance and returns distance_meters
    origin = location

    url =
      "#{@autocomplete_endpoint}?input=#{URI.encode_www_form(query)}&api_key=#{URI.encode_www_form(api_key)}&location=#{URI.encode_www_form(location)}&radius=#{@default_radius}&origin=#{URI.encode_www_form(origin)}&limit=#{@max_results + 4}"

    :get
    |> Finch.build(url)
    |> Finch.request(FoodWheel.Finch)
    |> handle_autocomplete_response()
  end

  # Build a search query that prioritizes restaurant results for Vietnamese food names.
  # Uses "nhà hàng" (restaurant) prefix for better Goong results.
  defp build_search_query(food_name) do
    # If the food name already contains a restaurant prefix, use as-is
    food_lower = String.downcase(food_name)

    if String.contains?(food_lower, ~w(nhà hàng quán ăn cửa hàng)) do
      food_name
    else
      "nhà hàng #{food_name}"
    end
  end

  defp handle_autocomplete_response({:ok, %{status: 200, body: resp_body}}) do
    case Jason.decode(resp_body) do
      {:ok, %{"predictions" => predictions}} when is_list(predictions) ->
        entries =
          Enum.map(predictions, fn pred ->
            %{
              place_id: pred["place_id"],
              description: pred["description"],
              types: pred["types"] || [],
              distance_meters: pred["distance_meters"]
            }
          end)

        {:ok, entries}

      {:ok, _} ->
        {:ok, []}

      {:error, reason} ->
        {:error, {:invalid_goong_json, reason}}
    end
  end

  defp handle_autocomplete_response({:ok, %{status: status, body: resp_body}}) do
    {:error, {:goong_http_error, status, resp_body}}
  end

  defp handle_autocomplete_response({:error, reason}) do
    {:error, {:goong_request_failed, reason}}
  end

  defp fetch_details(entries, api_key) do
    suggestions =
      entries
      |> Task.async_stream(
        fn %{place_id: place_id} ->
          fetch_detail(place_id, api_key)
        end,
        max_concurrency: 3,
        ordered: true
      )
      |> Enum.flat_map(fn
        {:ok, {:ok, suggestion}} ->
          [suggestion]

        {:ok, {:error, reason}} ->
          Logger.warning("Goong Place Detail error: #{inspect(reason)}")
          []

        {:exit, reason} ->
          Logger.warning("Goong Place Detail task exited: #{inspect(reason)}")
          []
      end)

    {:ok, suggestions}
  end

  defp fetch_detail(place_id, api_key) do
    url =
      "#{@detail_endpoint}?place_id=#{URI.encode_www_form(place_id)}&api_key=#{URI.encode_www_form(api_key)}"

    :get
    |> Finch.build(url)
    |> Finch.request(FoodWheel.Finch)
    |> handle_detail_response()
  end

  defp handle_detail_response({:ok, %{status: 200, body: resp_body}}) do
    case Jason.decode(resp_body) do
      {:ok, %{"result" => result}} ->
        {:ok, parse_detail(result)}

      {:ok, _} ->
        {:ok, %{name: nil, url: nil, address: nil, place_id: nil}}

      {:error, reason} ->
        {:error, {:invalid_goong_json, reason}}
    end
  end

  defp handle_detail_response({:ok, %{status: status, body: resp_body}}) do
    {:error, {:goong_http_error, status, resp_body}}
  end

  defp handle_detail_response({:error, reason}) do
    {:error, {:goong_request_failed, reason}}
  end

  defp parse_detail(result) do
    name = result["name"]
    address = result["formatted_address"]
    place_id = result["place_id"]

    url =
      cond do
        is_binary(result["url"]) and result["url"] != "" ->
          result["url"]

        is_binary(name) and is_binary(address) and name != "" and address != "" ->
          "https://www.google.com/maps/search/?api=1&query=#{URI.encode_www_form("#{name} #{address}")}"

        true ->
          nil
      end

    %{
      name: name,
      url: url,
      address: address,
      place_id: place_id
    }
  end

  defp api_key do
    :food_wheel
    |> Application.get_env(:goong, [])
    |> Keyword.get(:api_key)
  end
end