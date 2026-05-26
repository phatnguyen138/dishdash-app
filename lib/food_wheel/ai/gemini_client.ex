defmodule FoodWheel.AI.GeminiClient do
  @moduledoc """
  Server-side Gemini adapter for restaurant suggestion use-cases.
  """

  @gemini_base "https://generativelanguage.googleapis.com/v1beta/models"
  @default_model "gemini-2.5-flash"
  @max_items 6

  @type suggestion :: %{
          name: String.t(),
          url: String.t() | nil,
          address: String.t() | nil,
          place_id: String.t() | nil,
          reason: String.t()
        }

  @spec restaurants_for_food(String.t(), float(), float()) ::
          {:ok, [suggestion()]} | {:error, term()}
  def restaurants_for_food(food_name, lat, lng) do
    prompt =
      """
      Tìm 6 quán ăn ngon cho món #{food_name} gần tọa độ #{lat}, #{lng}.
      Trả về danh sách ngắn gọn theo từng dòng, có tên quán và link Google Maps nếu có.
      """

    with {:ok, body} <- call_generate_content(prompt),
         {:ok, suggestions} <- extract_suggestions(body, @max_items) do
      {:ok, suggestions}
    end
  end

  @spec chat_suggestions(String.t(), String.t(), String.t(), float(), float()) ::
          {:ok, [suggestion()]} | {:error, term()}
  def chat_suggestions(location_name, my_food, other_food, lat, lng) do
    prompt =
      if my_food == other_food do
        """
        Gợi ý 6 quán cho món #{my_food} tại #{location_name} gần tọa độ #{lat}, #{lng}.
        Trả về mỗi dòng gồm tên quán và link Google Maps (nếu có).
        """
      else
        """
        Hai người muốn ăn #{my_food} và #{other_food} tại #{location_name} gần tọa độ #{lat}, #{lng}.
        Gợi ý 6 quán phù hợp, mỗi dòng gồm tên quán và link Google Maps (nếu có).
        """
      end

    with {:ok, body} <- call_generate_content(prompt),
         {:ok, suggestions} <- extract_suggestions(body, @max_items) do
      {:ok, suggestions}
    end
  end

  @spec rerank_restaurants([map()], String.t(), String.t()) ::
          {:ok, [suggestion()]} | {:error, term()}
  def rerank_restaurants(restaurants, my_food, other_food) do
    restaurant_lines =
      restaurants
      |> Enum.with_index(1)
      |> Enum.map(fn {r, i} ->
        line = "#{i}. #{r[:name]}"
        line = if r[:address], do: "#{line} — #{r[:address]}", else: line
        line
      end)
      |> Enum.join("\n")

    prompt =
      """
      Dưới đây là #{length(restaurants)} quán ăn gần bạn:

      #{restaurant_lines}

      Hai người muốn ăn "#{my_food}" và "#{other_food}".
      Hãy chọn những quán phù hợp nhất cho cả hai người, sắp xếp theo mức độ phù hợp giảm dần.

      Trả về JSON theo định dạng:
      {"restaurants": [{"name": "tên quán", "reason": "giải thích ngắn gọn bằng tiếng Việt tại sao quán này phù hợp"}]}

      KHÔNG cần cung cấp link hay URL. Chỉ cần tên quán và lý do.
      """

    with {:ok, body} <- call_generate_content(prompt),
         {:ok, ranked} <- parse_rerank_response(body, restaurants) do
      {:ok, ranked}
    end
  end

  defp parse_rerank_response(body, input_restaurants) do
    name_to_input =
      input_restaurants
      |> Enum.map(fn r -> {String.downcase(r[:name] || ""), r} end)
      |> Map.new()

    text = extract_candidate_text(body)

    items =
      case decode_json_text_or_empty(text) do
        %{"restaurants" => restaurants} when is_list(restaurants) ->
          restaurants

        decoded when is_map(decoded) ->
          case Map.get(decoded, "restaurants") do
            list when is_list(list) -> list
            _ -> []
          end

        _ ->
          parse_rerank_plain_text(text)
      end

    ranked =
      items
      |> Enum.map(fn item ->
        name = clean_name(Map.get(item, "name"))
        reason = Map.get(item, "reason") || ""
        input = Map.get(name_to_input, String.downcase(name), %{})

        %{
          name: name,
          url: Map.get(input, :url),
          address: Map.get(input, :address) || Map.get(input, :address),
          place_id: Map.get(input, :place_id),
          reason: to_string(reason)
        }
      end)
      |> Enum.filter(fn r -> r.name != "" end)

    {:ok, ranked}
  end

  defp parse_rerank_plain_text(text) when is_binary(text) do
    text
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(fn line ->
      case String.split(line, " - ", parts: 2) do
        [name, reason] ->
          %{
            "name" => String.replace(name, ~r/^[-*\d\.\)\s]+/, "") |> String.trim(),
            "reason" => reason
          }

        [name] ->
          %{
            "name" => String.replace(name, ~r/^[-*\d\.\)\s]+/, "") |> String.trim(),
            "reason" => ""
          }
      end
    end)
  end

  defp parse_rerank_plain_text(_), do: []

  defp call_generate_content(prompt) do
    api_key = api_key()
    model = model()

    if is_binary(api_key) and api_key != "" do
      url = "#{@gemini_base}/#{model}:generateContent"

      payload = %{
        contents: [
          %{
            parts: [
              %{text: prompt}
            ]
          }
        ],
        generationConfig: %{
          temperature: 0.3,
          responseMimeType: "application/json"
        }
      }

      body = Jason.encode!(payload)

      headers = [
        {~c"content-type", ~c"application/json"},
        {~c"x-goog-api-key", String.to_charlist(api_key)}
      ]

      _ = Application.ensure_all_started(:inets)
      _ = Application.ensure_all_started(:ssl)

      case :httpc.request(
             :post,
             {String.to_charlist(url), headers, ~c"application/json", body},
             [],
             []
           ) do
        {:ok, {{_, 200, _}, _resp_headers, resp_body}} ->
          decode_response(resp_body)

        {:ok, {{_, status, _}, _resp_headers, resp_body}} ->
          {:error, {:gemini_http_error, status, to_string(resp_body)}}

        {:error, reason} ->
          {:error, {:gemini_request_failed, reason}}
      end
    else
      {:error, :missing_gemini_api_key}
    end
  end

  defp decode_response(resp_body) when is_binary(resp_body) do
    case Jason.decode(resp_body) do
      {:ok, json} -> {:ok, json}
      {:error, reason} -> {:error, {:invalid_gemini_json, reason}}
    end
  end

  defp decode_response(resp_body) do
    resp_body
    |> to_string()
    |> decode_response()
  end

  defp extract_suggestions(body, max_items) do
    grounding_items = extract_from_grounding_chunks(body)

    text_items =
      body
      |> extract_candidate_text()
      |> decode_json_text_or_empty()
      |> extract_from_text_json_or_plain()

    suggestions =
      (grounding_items ++ text_items)
      |> Enum.filter(&valid_suggestion?/1)
      |> dedupe_by_name()
      |> Enum.take(max_items)

    {:ok, suggestions}
  end

  defp decode_json_text_or_empty(text) when is_binary(text) do
    case Jason.decode(text) do
      {:ok, decoded} -> decoded
      {:error, _} -> text
    end
  end

  defp decode_json_text_or_empty(value), do: value

  defp extract_from_text_json_or_plain(%{"restaurants" => restaurants})
       when is_list(restaurants) do
    restaurants
    |> Enum.map(fn item ->
      %{
        name: clean_name(Map.get(item, "name")),
        url: clean_url(Map.get(item, "url")),
        address: clean_name(Map.get(item, "address"))
      }
    end)
  end

  defp extract_from_text_json_or_plain(text) when is_binary(text), do: extract_from_text(text)
  defp extract_from_text_json_or_plain(_), do: []

  defp extract_from_grounding_chunks(body) do
    body
    |> get_in(["candidates"])
    |> List.wrap()
    |> Enum.flat_map(fn candidate ->
      candidate
      |> get_in(["groundingMetadata", "groundingChunks"])
      |> List.wrap()
      |> Enum.map(fn chunk ->
        maps = Map.get(chunk, "maps", %{})

        %{
          name: clean_name(Map.get(maps, "title")),
          url: clean_url(Map.get(maps, "uri")),
          address: nil
        }
      end)
    end)
  end

  defp extract_candidate_text(body) do
    body
    |> get_in(["candidates"])
    |> List.wrap()
    |> Enum.flat_map(fn candidate ->
      candidate
      |> get_in(["content", "parts"])
      |> List.wrap()
      |> Enum.map(&Map.get(&1, "text", ""))
    end)
    |> Enum.join("\n")
  end

  defp extract_from_text(text) when is_binary(text) do
    text
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(fn line ->
      url =
        case Regex.run(~r/https?:\/\/[^\s\)]+/, line) do
          [found | _] -> clean_url(found)
          _ -> nil
        end

      name =
        line
        |> String.replace(~r/https?:\/\/[^\s\)]+/, "")
        |> String.replace(~r/^[-*\d\.\)\s]+/, "")
        |> String.trim()

      %{
        name: clean_name(name),
        url: url,
        address: nil
      }
    end)
  end

  defp valid_suggestion?(%{name: name}) when is_binary(name), do: name != ""
  defp valid_suggestion?(_), do: false

  defp dedupe_by_name(items) do
    items
    |> Enum.reduce({MapSet.new(), []}, fn item, {seen, acc} ->
      key = String.downcase(item.name)

      if MapSet.member?(seen, key) do
        {seen, acc}
      else
        {MapSet.put(seen, key), [item | acc]}
      end
    end)
    |> elem(1)
    |> Enum.reverse()
  end

  defp clean_name(nil), do: ""
  defp clean_name(name), do: name |> to_string() |> String.trim()

  defp clean_url(nil), do: nil

  defp clean_url(url) do
    value = url |> to_string() |> String.trim()
    if value == "", do: nil, else: value
  end

  defp api_key do
    :food_wheel
    |> Application.get_env(:gemini, [])
    |> Keyword.get(:api_key)
  end

  defp model do
    :food_wheel
    |> Application.get_env(:gemini, [])
    |> Keyword.get(:model, @default_model)
  end
end
