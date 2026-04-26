defmodule FoodWheel.PlacesTest do
  use ExUnit.Case, async: false

  alias FoodWheel.Places

  setup do
    on_exit(fn ->
      :meck.unload(Finch)
    end)

    :meck.new(Finch, [:no_link])
    {:ok, finch: Finch}
  end

  describe "search_restaurants/3" do
    test "success: returns list of restaurant suggestions" do
      auto_complete_response = %{
        "predictions" => [
          %{"place_id" => "place_id_1", "description" => "Bún Chả Hương Liên, 123 Lê Lợi"},
          %{"place_id" => "place_id_2", "description" => "Phở Lò, 456 Nguyễn Huệ"}
        ],
        "status" => "OK"
      }

      detail_response_1 = %{
        "result" => %{
          "name" => "Bún Chả Hương Liên",
          "formatted_address" => "123 Lê Lợi, Hồ Chí Minh, Vietnam",
          "geometry" => %{"location" => %{"lat" => 10.7769, "lng" => 106.7009}}
        },
        "status" => "OK"
      }

      detail_response_2 = %{
        "result" => %{
          "name" => "Phở Lò",
          "formatted_address" => "456 Nguyễn Huệ, Hồ Chí Minh, Vietnam",
          "geometry" => %{"location" => %{"lat" => 10.8000, "lng" => 106.7000}}
        },
        "status" => "OK"
      }

      :meck.expect(Finch, :build, fn :get, _url -> {:ok, :built_request} end)

      :meck.expect(
        Finch,
        :request,
        2,
        :meck.seq([
          {:ok, %{status: 200, body: Jason.encode!(auto_complete_response)}},
          {:ok, %{status: 200, body: Jason.encode!(detail_response_1)}},
          {:ok, %{status: 200, body: Jason.encode!(detail_response_2)}}
        ])
      )

      Application.put_env(:food_wheel, :goong, api_key: "test_api_key")

      result = Places.search_restaurants("pho", 10.7769, 106.7009)

      assert {:ok, suggestions} = result
      assert is_list(suggestions)
      assert length(suggestions) == 2

      first = Enum.at(suggestions, 0)
      assert first.name == "Bún Chả Hương Liên"

      assert first.url ==
               "https://www.google.com/maps/search/B%C3%BAn%20Ch%E1%BA%A3%20H%C6%B0%C6%A1ng%20Li%C3%AAn/@10.7769,106.7009"

      assert first.address == "123 Lê Lợi, Hồ Chí Minh, Vietnam"

      second = Enum.at(suggestions, 1)
      assert second.name == "Phở Lò"
      assert second.url == "https://www.google.com/maps/search/Ph%E1%BB%9F%20L%C3%B2/@10.8,106.7"
      assert second.address == "456 Nguyễn Huệ, Hồ Chí Minh, Vietnam"
    end

    test "missing API key: returns error atom" do
      Application.delete_env(:food_wheel, :goong)

      result = Places.search_restaurants("pho", 10.7769, 106.7009)

      assert result == {:error, :missing_goong_api_key}
    end

    test "empty API key: returns error atom" do
      Application.put_env(:food_wheel, :goong, api_key: "")

      result = Places.search_restaurants("pho", 10.7769, 106.7009)

      assert result == {:error, :missing_goong_api_key}
    end

    test "HTTP 403 error: returns error tuple with status and body" do
      :meck.expect(Finch, :build, fn :get, _url -> {:ok, :built_request} end)

      :meck.expect(Finch, :request, fn _req, FoodWheel.Finch ->
        {:ok, %{status: 403, body: "Forbidden"}}
      end)

      Application.put_env(:food_wheel, :goong, api_key: "test_api_key")

      result = Places.search_restaurants("pho", 10.7769, 106.7009)

      assert result == {:error, {:goong_http_error, 403, "Forbidden"}}
    end

    test "HTTP 429 rate limit: returns error tuple with status and body" do
      :meck.expect(Finch, :build, fn :get, _url -> {:ok, :built_request} end)

      :meck.expect(Finch, :request, fn _req, FoodWheel.Finch ->
        {:ok, %{status: 429, body: "Rate limit exceeded"}}
      end)

      Application.put_env(:food_wheel, :goong, api_key: "test_api_key")

      result = Places.search_restaurants("pho", 10.7769, 106.7009)

      assert result == {:error, {:goong_http_error, 429, "Rate limit exceeded"}}
    end

    test "empty predictions: returns empty list" do
      empty_response = %{
        "predictions" => [],
        "status" => "OK"
      }

      :meck.expect(Finch, :build, fn :get, _url -> {:ok, :built_request} end)

      :meck.expect(Finch, :request, fn _req, FoodWheel.Finch ->
        {:ok, %{status: 200, body: Jason.encode!(empty_response)}}
      end)

      Application.put_env(:food_wheel, :goong, api_key: "test_api_key")

      result = Places.search_restaurants("nonexistent_food", 10.7769, 106.7009)

      assert result == {:ok, []}
    end

    test "request failed: returns error tuple" do
      :meck.expect(Finch, :build, fn :get, _url -> {:ok, :built_request} end)

      :meck.expect(Finch, :request, fn _req, FoodWheel.Finch ->
        {:error, :econnrefused}
      end)

      Application.put_env(:food_wheel, :goong, api_key: "test_api_key")

      result = Places.search_restaurants("pho", 10.7769, 106.7009)

      assert {:error, {:goong_request_failed, :econnrefused}} = result
    end
  end
end
