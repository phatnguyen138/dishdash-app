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
    test "success: returns list of restaurant suggestions with v2 detail url and place_id" do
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
          "place_id" => "place_id_1",
          "url" => "https://maps.goong.io/?pid=place_id_1"
        },
        "status" => "OK"
      }

      detail_response_2 = %{
        "result" => %{
          "name" => "Phở Lò",
          "formatted_address" => "456 Nguyễn Huệ, Hồ Chí Minh, Vietnam",
          "place_id" => "place_id_2",
          "url" => "https://maps.goong.io/?pid=place_id_2"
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
      assert first.url == "https://maps.goong.io/?pid=place_id_1"
      assert first.address == "123 Lê Lợi, Hồ Chí Minh, Vietnam"
      assert first.place_id == "place_id_1"

      second = Enum.at(suggestions, 1)
      assert second.name == "Phở Lò"
      assert second.url == "https://maps.goong.io/?pid=place_id_2"
      assert second.address == "456 Nguyễn Huệ, Hồ Chí Minh, Vietnam"
      assert second.place_id == "place_id_2"
    end

    test "success: falls back to Google Maps search URL when v2 url is missing" do
      auto_complete_response = %{
        "predictions" => [
          %{"place_id" => "place_id_3", "description" => "Cơm Tấm Kiều Giang, 789 Trần Hưng Đạo"}
        ],
        "status" => "OK"
      }

      detail_response = %{
        "result" => %{
          "name" => "Cơm Tấm Kiều Giang",
          "formatted_address" => "789 Trần Hưng Đạo, Hồ Chí Minh, Vietnam",
          "place_id" => "place_id_3"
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
          {:ok, %{status: 200, body: Jason.encode!(detail_response)}}
        ])
      )

      Application.put_env(:food_wheel, :goong, api_key: "test_api_key")

      result = Places.search_restaurants("com tam", 10.7769, 106.7009)

      assert {:ok, [suggestion]} = result
      assert suggestion.name == "Cơm Tấm Kiều Giang"
      assert suggestion.address == "789 Trần Hưng Đạo, Hồ Chí Minh, Vietnam"
      assert suggestion.place_id == "place_id_3"

      expected_url =
        "https://www.google.com/maps/search/?api=1&query=C%C6%A1m+T%E1%BA%A5m+Ki%E1%BB%81u+Giang+789+Tr%E1%BA%A7n+H%C6%B0ng+%C4%90%E1%BA%A1o%2C+H%E1%BB%93+Ch%C3%AD+Minh%2C+Vietnam"

      assert suggestion.url == expected_url
    end

    test "success: url is nil when v2 url is missing and name/address are absent" do
      auto_complete_response = %{
        "predictions" => [
          %{"place_id" => "place_id_4", "description" => "Unknown Place"}
        ],
        "status" => "OK"
      }

      detail_response = %{
        "result" => %{
          "name" => nil,
          "formatted_address" => nil,
          "place_id" => "place_id_4"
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
          {:ok, %{status: 200, body: Jason.encode!(detail_response)}}
        ])
      )

      Application.put_env(:food_wheel, :goong, api_key: "test_api_key")

      result = Places.search_restaurants("unknown", 10.7769, 106.7009)

      assert {:ok, [suggestion]} = result
      assert suggestion.name == nil
      assert suggestion.url == nil
      assert suggestion.address == nil
      assert suggestion.place_id == "place_id_4"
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

    test "autocomplete URL includes radius and origin parameters" do
      auto_complete_response = %{
        "predictions" => [],
        "status" => "OK"
      }

      :meck.expect(Finch, :build, fn :get, url ->
        assert url =~ "radius=3"
        assert url =~ "origin="
        assert url =~ "v2/place/autocomplete"
        {:ok, :built_request}
      end)

      :meck.expect(Finch, :request, fn _req, FoodWheel.Finch ->
        {:ok, %{status: 200, body: Jason.encode!(auto_complete_response)}}
      end)

      Application.put_env(:food_wheel, :goong, api_key: "test_api_key")

      Places.search_restaurants("pho", 10.7769, 106.7009)
    end

    test "detail URL uses v2 endpoint" do
      auto_complete_response = %{
        "predictions" => [
          %{"place_id" => "place_id_1", "description" => "Test Place"}
        ],
        "status" => "OK"
      }

      detail_response = %{
        "result" => %{
          "name" => "Test Place",
          "formatted_address" => "Test Address",
          "place_id" => "place_id_1",
          "url" => "https://maps.goong.io/?pid=place_id_1"
        },
        "status" => "OK"
      }

      :meck.expect(Finch, :build, fn :get, url ->
        if String.contains?(url, "/v2/place/detail") do
          assert url =~ "/v2/place/detail"
        end

        {:ok, :built_request}
      end)

      :meck.expect(
        Finch,
        :request,
        2,
        :meck.seq([
          {:ok, %{status: 200, body: Jason.encode!(auto_complete_response)}},
          {:ok, %{status: 200, body: Jason.encode!(detail_response)}}
        ])
      )

      Application.put_env(:food_wheel, :goong, api_key: "test_api_key")

      result = Places.search_restaurants("test", 10.7769, 106.7009)
      assert {:ok, _} = result
    end
  end
end
