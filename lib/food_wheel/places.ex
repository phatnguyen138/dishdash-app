defmodule FoodWheel.Places do
  @moduledoc "Goong.io API client for restaurant lookups."

  require Logger

  @autocomplete_endpoint "https://rsapi.goong.io/Place/AutoComplete"
  @detail_endpoint "https://rsapi.goong.io/Place/Detail"
  @max_results 6

  @type suggestion :: %{name: String.t(), url: String.t() | nil, address: String.t() | nil}

  @spec search_restaurants(String.t(), float(), float()) ::
          {:ok, [suggestion()]} | {:error, term()}
  def search_restaurants(food_name, lat, lng) do
    api_key = api_key()

    if is_binary(api_key) and api_key != "" do
      result =
        case autocomplete(food_name, api_key, lat, lng) do
          {:ok, []} ->
            {:ok, []}

          {:ok, place_ids} when is_list(place_ids) ->
            fetch_details(place_ids, api_key)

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

  defp autocomplete(food_name, api_key, lat, lng) do
    query = "quán #{food_name}"
    location = "#{lat},#{lng}"

    url =
      "#{@autocomplete_endpoint}?input=#{URI.encode_www_form(query)}&api_key=#{URI.encode_www_form(api_key)}&location=#{URI.encode_www_form(location)}&limit=#{@max_results}"

    :get
    |> Finch.build(url)
    |> Finch.request(FoodWheel.Finch)
    |> handle_autocomplete_response()
  end

  defp handle_autocomplete_response({:ok, %{status: 200, body: resp_body}}) do
    case Jason.decode(resp_body) do
      {:ok, %{"predictions" => predictions}} when is_list(predictions) ->
        place_ids = Enum.map(predictions, & &1["place_id"])
        {:ok, place_ids}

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

  defp fetch_details(place_ids, api_key) do
    suggestions =
      place_ids
      |> Task.async_stream(
        fn place_id ->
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
        {:ok, %{name: nil, url: nil, address: nil}}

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

    lat = get_in(result, ["geometry", "location", "lat"])
    lng = get_in(result, ["geometry", "location", "lng"])

    url =
      if is_number(lat) and is_number(lng) do
        "https://www.google.com/maps/search/#{URI.encode_www_form(name || "")}/@#{lat},#{lng}"
      else
        nil
      end

    %{
      name: name,
      url: url,
      address: address
    }
  end

  defp api_key do
    :food_wheel
    |> Application.get_env(:goong, [])
    |> Keyword.get(:api_key)
  end
end
