defmodule FoodWheel.AITest do
  use ExUnit.Case, async: false

  alias FoodWheel.AI

  describe "restaurants_for_spin_result/2" do
    setup do
      on_exit(fn ->
        :meck.unload(Finch)
      end)

      :meck.new(Finch, [:no_link])
      Application.put_env(:food_wheel, :goong, api_key: "test_goong_key")

      :ok
    end

    test "delegates to Places.search_restaurants/3" do
      auto_complete_response = %{
        "predictions" => [
          %{"place_id" => "pid1", "description" => "Quán Phở, 123 Lê Lợi"}
        ],
        "status" => "OK"
      }

      detail_response = %{
        "result" => %{
          "name" => "Quán Phở",
          "formatted_address" => "123 Lê Lợi, HCM",
          "geometry" => %{"location" => %{"lat" => 10.7769, "lng" => 106.7009}}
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

      result = AI.restaurants_for_spin_result("phở", %{lat: 10.7769, lng: 106.7009})

      assert {:ok, [suggestion]} = result
      assert suggestion.name == "Quán Phở"
    end

    test "returns error when Places returns error" do
      Application.delete_env(:food_wheel, :goong)

      result = AI.restaurants_for_spin_result("phở", %{lat: 10.7769, lng: 106.7009})

      assert result == {:error, :missing_goong_api_key}
    end
  end

  describe "suggestions_for_chat/4" do
    setup do
      on_exit(fn ->
        :meck.unload(FoodWheel.Places)
        :meck.unload(FoodWheel.AI.GeminiClient)
      end)

      :meck.new(FoodWheel.Places, [:no_link])
      :meck.new(FoodWheel.AI.GeminiClient, [:no_link])

      :ok
    end

    test "calls Places first, then GeminiClient.rerank_restaurants" do
      goong_results = [
        %{
          name: "Quán Phở A",
          url: "https://maps.google.com/a",
          address: "123 Lê Lợi",
          place_id: "pa1"
        },
        %{
          name: "Quán Bún B",
          url: "https://maps.google.com/b",
          address: "456 Nguyễn Huệ",
          place_id: "pb1"
        }
      ]

      :meck.expect(FoodWheel.Places, :search_restaurants, fn "phở và bún", 10.7769, 106.7009 ->
        {:ok, goong_results}
      end)

      reranked_results = [
        %{
          name: "Quán Phở A",
          url: "https://maps.google.com/a",
          address: "123 Lê Lợi",
          place_id: "pa1",
          reason: "Phù hợp cho cả hai"
        },
        %{
          name: "Quán Bún B",
          url: "https://maps.google.com/b",
          address: "456 Nguyễn Huệ",
          place_id: "pb1",
          reason: "Có cả phở và bún"
        }
      ]

      :meck.expect(FoodWheel.AI.GeminiClient, :rerank_restaurants, fn ^goong_results,
                                                                      "phở",
                                                                      "bún" ->
        {:ok, reranked_results}
      end)

      result = AI.suggestions_for_chat("Quận 1", "phở", "bún", %{lat: 10.7769, lng: 106.7009})

      assert {:ok, suggestions} = result
      assert length(suggestions) == 2
      assert hd(suggestions).reason == "Phù hợp cho cả hai"
      assert hd(suggestions).place_id == "pa1"
    end

    test "uses single food when both foods are the same" do
      :meck.expect(FoodWheel.Places, :search_restaurants, fn "phở", 10.7769, 106.7009 ->
        {:ok, [%{name: "Quán Phở", url: nil, address: "123 Lê Lợi", place_id: "p1"}]}
      end)

      :meck.expect(FoodWheel.AI.GeminiClient, :rerank_restaurants, fn _, "phở", "phở" ->
        {:ok,
         [%{name: "Quán Phở", url: nil, address: "123 Lê Lợi", place_id: "p1", reason: "Tốt"}]}
      end)

      result = AI.suggestions_for_chat("Quận 1", "phở", "phở", %{lat: 10.7769, lng: 106.7009})

      assert {:ok, [suggestion]} = result
      assert suggestion.name == "Quán Phở"
      assert suggestion.reason == "Tốt"
    end

    test "uses other_food when my_food is empty" do
      :meck.expect(FoodWheel.Places, :search_restaurants, fn "bún", 10.7769, 106.7009 ->
        {:ok, [%{name: "Quán Bún", url: nil, address: "789 Trần Hưng Đạo", place_id: "pb2"}]}
      end)

      :meck.expect(FoodWheel.AI.GeminiClient, :rerank_restaurants, fn _, "", "bún" ->
        {:ok,
         [
           %{
             name: "Quán Bún",
             url: nil,
             address: "789 Trần Hưng Đạo",
             place_id: "pb2",
             reason: "Bún ngon"
           }
         ]}
      end)

      result = AI.suggestions_for_chat("Quận 1", "", "bún", %{lat: 10.7769, lng: 106.7009})

      assert {:ok, [suggestion]} = result
      assert suggestion.name == "Quán Bún"
    end

    test "returns empty list when Places returns no results" do
      :meck.expect(FoodWheel.Places, :search_restaurants, fn _, _, _ -> {:ok, []} end)

      result = AI.suggestions_for_chat("Quận 1", "phở", "bún", %{lat: 10.7769, lng: 106.7009})

      assert result == {:ok, []}
    end

    test "propagates error from Places" do
      :meck.expect(FoodWheel.Places, :search_restaurants, fn _, _, _ ->
        {:error, :missing_goong_api_key}
      end)

      result = AI.suggestions_for_chat("Quận 1", "phở", "bún", %{lat: 10.7769, lng: 106.7009})

      assert result == {:error, :missing_goong_api_key}
    end

    test "propagates error from GeminiClient.rerank_restaurants" do
      :meck.expect(FoodWheel.Places, :search_restaurants, fn _, _, _ ->
        {:ok, [%{name: "Quán A", url: nil, address: nil, place_id: "p1"}]}
      end)

      :meck.expect(FoodWheel.AI.GeminiClient, :rerank_restaurants, fn _, _, _ ->
        {:error, :missing_gemini_api_key}
      end)

      result = AI.suggestions_for_chat("Quận 1", "phở", "bún", %{lat: 10.7769, lng: 106.7009})

      assert result == {:error, :missing_gemini_api_key}
    end
  end
end
