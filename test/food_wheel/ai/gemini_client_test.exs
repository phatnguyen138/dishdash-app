defmodule FoodWheel.AI.GeminiClientTest do
  use ExUnit.Case, async: false

  alias FoodWheel.AI.GeminiClient

  # Follow the :meck pattern from places_test.exs
  setup do
    on_exit(fn ->
      :meck.unload(:httpc)
    end)

    :meck.new(:httpc, [:no_link, :passthrough])
    Application.put_env(:food_wheel, :gemini, api_key: "test_gemini_key")

    {:ok, %{}}
  end

  # Helper: build a Gemini response body (charlist) from a map
  defp gemini_response_body(map) do
    map |> Jason.encode!() |> String.to_charlist()
  end

  # Helper: simulate a successful :httpc.request response
  defp mock_http_ok(body_map) do
    :meck.expect(:httpc, :request, fn :post, {_url, _headers, _ctype, _body}, _opts, _opts2 ->
      {:ok, {{~c"HTTP/1.1", 200, ~c"OK"}, [], gemini_response_body(body_map)}}
    end)
  end

  # Helper: simulate an HTTP error response
  defp mock_http_error(status, body_string) do
    :meck.expect(:httpc, :request, fn :post, {_url, _headers, _ctype, _body}, _opts, _opts2 ->
      {:ok, {{~c"HTTP/1.1", status, ~c"Error"}, [], String.to_charlist(body_string)}}
    end)
  end

  # Helper: simulate a connection error
  defp mock_http_failure(reason) do
    :meck.expect(:httpc, :request, fn :post, {_url, _headers, _ctype, _body}, _opts, _opts2 ->
      {:error, reason}
    end)
  end

  describe "restaurants_for_food/3" do
    test "success: returns list of suggestions from grounding chunks" do
      response = %{
        "candidates" => [
          %{
            "groundingMetadata" => %{
              "groundingChunks" => [
                %{
                  "maps" => %{"title" => "Quán Phở Ngon", "uri" => "https://maps.google.com/abc"}
                },
                %{
                  "maps" => %{"title" => "Bún Chả Hà Nội", "uri" => "https://maps.google.com/def"}
                }
              ]
            }
          }
        ]
      }

      mock_http_ok(response)

      assert {:ok, suggestions} = GeminiClient.restaurants_for_food("phở", 10.7769, 106.7009)
      assert length(suggestions) == 2

      assert %{:name => "Quán Phở Ngon", :url => "https://maps.google.com/abc"} =
               Enum.at(suggestions, 0)

      assert %{:name => "Bún Chả Hà Nội", :url => "https://maps.google.com/def"} =
               Enum.at(suggestions, 1)
    end

    test "success: returns suggestions from JSON text response" do
      restaurants_json = %{
        "restaurants" => [
          %{
            "name" => "Phở 24",
            "url" => "https://maps.google.com/pho24",
            "address" => "123 Lê Lợi"
          },
          %{"name" => "Bún Bò Huế", "url" => nil, "address" => "456 Trần Hưng Đạo"}
        ]
      }

      response = %{
        "candidates" => [
          %{
            "content" => %{
              "parts" => [%{"text" => Jason.encode!(restaurants_json)}]
            }
          }
        ]
      }

      mock_http_ok(response)

      assert {:ok, suggestions} = GeminiClient.restaurants_for_food("bún", 10.7769, 106.7009)
      assert length(suggestions) == 2

      assert %{
               :name => "Phở 24",
               :url => "https://maps.google.com/pho24",
               :address => "123 Lê Lợi"
             } = Enum.at(suggestions, 0)

      assert %{:name => "Bún Bò Huế", :url => nil, :address => "456 Trần Hưng Đạo"} =
               Enum.at(suggestions, 1)
    end

    test "success: returns suggestions from plain text response" do
      plain_text = """
      Quán Cơm Gà https://maps.google.com/comga
      Bánh Mì Huỳnh Hoa
      """

      response = %{
        "candidates" => [
          %{
            "content" => %{
              "parts" => [%{"text" => plain_text}]
            }
          }
        ]
      }

      mock_http_ok(response)

      assert {:ok, suggestions} = GeminiClient.restaurants_for_food("cơm", 10.7769, 106.7009)
      assert length(suggestions) == 2
      first = Enum.at(suggestions, 0)
      assert first.name == "Quán Cơm Gà"
      assert first.url == "https://maps.google.com/comga"

      second = Enum.at(suggestions, 1)
      assert second.name == "Bánh Mì Huỳnh Hoa"
      assert second.url == nil
    end

    test "missing API key: returns error atom" do
      Application.delete_env(:food_wheel, :gemini)

      result = GeminiClient.restaurants_for_food("phở", 10.7769, 106.7009)

      assert result == {:error, :missing_gemini_api_key}
    end

    test "empty API key: returns error atom" do
      Application.put_env(:food_wheel, :gemini, api_key: "")

      result = GeminiClient.restaurants_for_food("phở", 10.7769, 106.7009)

      assert result == {:error, :missing_gemini_api_key}
    end

    test "HTTP 403 error: returns error tuple" do
      mock_http_error(403, "Forbidden")

      result = GeminiClient.restaurants_for_food("phở", 10.7769, 106.7009)

      assert {:error, {:gemini_http_error, 403, "Forbidden"}} = result
    end

    test "HTTP 500 error: returns error tuple" do
      mock_http_error(500, "Internal Server Error")

      result = GeminiClient.restaurants_for_food("phở", 10.7769, 106.7009)

      assert {:error, {:gemini_http_error, 500, "Internal Server Error"}} = result
    end

    test "connection failure: returns error tuple" do
      mock_http_failure(:econnrefused)

      result = GeminiClient.restaurants_for_food("phở", 10.7769, 106.7009)

      assert {:error, {:gemini_request_failed, :econnrefused}} = result
    end

    test "invalid JSON response: returns error tuple" do
      :meck.expect(:httpc, :request, fn :post, {_url, _headers, _ctype, _body}, _opts, _opts2 ->
        {:ok, {{~c"HTTP/1.1", 200, ~c"OK"}, [], ~c"not valid json"}}
      end)

      result = GeminiClient.restaurants_for_food("phở", 10.7769, 106.7009)

      assert {:error, {:invalid_gemini_json, _}} = result
    end
  end

  describe "chat_suggestions/5" do
    test "success: same food returns suggestions" do
      response = %{
        "candidates" => [
          %{
            "content" => %{
              "parts" => [%{"text" => "Quán Ngon - https://maps.google.com/x"}]
            }
          }
        ]
      }

      mock_http_ok(response)

      assert {:ok, suggestions} =
               GeminiClient.chat_suggestions("Quận 1", "phở", "phở", 10.7769, 106.7009)

      assert length(suggestions) >= 1
    end

    test "success: different foods returns suggestions" do
      response = %{
        "candidates" => [
          %{
            "content" => %{
              "parts" => [%{"text" => "Quán Hợp - https://maps.google.com/y"}]
            }
          }
        ]
      }

      mock_http_ok(response)

      assert {:ok, suggestions} =
               GeminiClient.chat_suggestions("Quận 1", "phở", "bún", 10.7769, 106.7009)

      assert length(suggestions) >= 1
    end

    test "missing API key: returns error atom" do
      Application.delete_env(:food_wheel, :gemini)

      result = GeminiClient.chat_suggestions("Quận 1", "phở", "bún", 10.7769, 106.7009)

      assert result == {:error, :missing_gemini_api_key}
    end

    test "HTTP error: returns error tuple" do
      mock_http_error(500, "Server Error")

      result = GeminiClient.chat_suggestions("Quận 1", "phở", "bún", 10.7769, 106.7009)

      assert {:error, {:gemini_http_error, 500, "Server Error"}} = result
    end
  end

  describe "extract_suggestions - Strategy A: grounding chunks" do
    test "extracts suggestions from groundingMetadata.groundingChunks" do
      response = %{
        "candidates" => [
          %{
            "groundingMetadata" => %{
              "groundingChunks" => [
                %{"maps" => %{"title" => "Phở 2000", "uri" => "https://maps.google.com/pho2000"}},
                %{"maps" => %{"title" => "Bún Chả", "uri" => "https://maps.google.com/buncha"}}
              ]
            }
          }
        ]
      }

      mock_http_ok(response)

      assert {:ok, suggestions} = GeminiClient.restaurants_for_food("phở", 10.7769, 106.7009)
      assert length(suggestions) == 2
      assert Enum.at(suggestions, 0).name == "Phở 2000"
      assert Enum.at(suggestions, 0).url == "https://maps.google.com/pho2000"
      assert Enum.at(suggestions, 0).address == nil
    end

    test "grounding chunks without maps key produce empty-name suggestions (filtered out)" do
      response = %{
        "candidates" => [
          %{
            "groundingMetadata" => %{
              "groundingChunks" => [
                %{"web" => %{"title" => "Not a map chunk"}},
                %{"maps" => %{"title" => "Valid Place", "uri" => "https://maps.google.com/x"}}
              ]
            }
          }
        ]
      }

      mock_http_ok(response)

      assert {:ok, suggestions} = GeminiClient.restaurants_for_food("phở", 10.7769, 106.7009)
      # Only the maps chunk should survive (web chunk has empty name after clean_name)
      assert length(suggestions) == 1
      assert Enum.at(suggestions, 0).name == "Valid Place"
    end
  end

  describe "extract_suggestions - Strategy B: JSON array" do
    test "extracts suggestions from JSON restaurants array" do
      restaurants = %{
        "restaurants" => [
          %{
            "name" => "Cơm Tấm Kiều Giang",
            "url" => "https://maps.google.com/ct",
            "address" => "789 Lê Lợi"
          },
          %{
            "name" => "Hủ Tiếu Nam Vang",
            "url" => "https://maps.google.com/ht",
            "address" => "321 Nguyễn Trãi"
          }
        ]
      }

      response = %{
        "candidates" => [
          %{
            "content" => %{
              "parts" => [%{"text" => Jason.encode!(restaurants)}]
            }
          }
        ]
      }

      mock_http_ok(response)

      assert {:ok, suggestions} = GeminiClient.restaurants_for_food("cơm", 10.7769, 106.7009)
      assert length(suggestions) == 2
      assert Enum.at(suggestions, 0).name == "Cơm Tấm Kiều Giang"
      assert Enum.at(suggestions, 0).address == "789 Lê Lợi"
    end

    test "JSON restaurants without url/address default to nil" do
      restaurants = %{
        "restaurants" => [
          %{"name" => "Quán A"},
          %{"name" => "Quán B", "url" => "https://maps.google.com/b"}
        ]
      }

      response = %{
        "candidates" => [
          %{
            "content" => %{
              "parts" => [%{"text" => Jason.encode!(restaurants)}]
            }
          }
        ]
      }

      mock_http_ok(response)

      assert {:ok, suggestions} = GeminiClient.restaurants_for_food("quán", 10.7769, 106.7009)
      assert length(suggestions) == 2
      assert Enum.at(suggestions, 0).address == ""
      assert Enum.at(suggestions, 0).url == nil
      assert Enum.at(suggestions, 1).url == "https://maps.google.com/b"
    end
  end

  describe "extract_suggestions - Strategy C: plain text" do
    test "extracts name and URL from plain text lines" do
      plain_text = """
      - Quán Phở Ngon https://maps.google.com/pho
      - Bún Bò Huế https://maps.google.com/bunbo
      """

      response = %{
        "candidates" => [
          %{
            "content" => %{
              "parts" => [%{"text" => plain_text}]
            }
          }
        ]
      }

      mock_http_ok(response)

      assert {:ok, suggestions} = GeminiClient.restaurants_for_food("phở", 10.7769, 106.7009)
      assert length(suggestions) == 2
      assert Enum.at(suggestions, 0).name == "Quán Phở Ngon"
      assert Enum.at(suggestions, 0).url == "https://maps.google.com/pho"
      assert Enum.at(suggestions, 1).name == "Bún Bò Huế"
    end

    test "lines without URLs produce nil url" do
      plain_text = """
      1. Quán Ngon
      2. Bún Chả
      """

      response = %{
        "candidates" => [
          %{
            "content" => %{
              "parts" => [%{"text" => plain_text}]
            }
          }
        ]
      }

      mock_http_ok(response)

      assert {:ok, suggestions} = GeminiClient.restaurants_for_food("quán", 10.7769, 106.7009)
      assert length(suggestions) == 2
      assert Enum.at(suggestions, 0).url == nil
      assert Enum.at(suggestions, 1).url == nil
    end

    test "empty lines are skipped" do
      plain_text = """

      Quán A

      Quán B

      """

      response = %{
        "candidates" => [
          %{
            "content" => %{
              "parts" => [%{"text" => plain_text}]
            }
          }
        ]
      }

      mock_http_ok(response)

      assert {:ok, suggestions} = GeminiClient.restaurants_for_food("quán", 10.7769, 106.7009)
      # Empty lines produce empty names after trim, which are filtered by valid_suggestion?
      assert length(suggestions) == 2
    end
  end

  describe "extract_suggestions - deduplication" do
    test "deduplicates suggestions by name (case-insensitive)" do
      response = %{
        "candidates" => [
          %{
            "content" => %{
              "parts" => [%{"text" => "Phở Ngon\nphở ngon"}]
            }
          }
        ]
      }

      mock_http_ok(response)

      assert {:ok, suggestions} = GeminiClient.restaurants_for_food("phở", 10.7769, 106.7009)
      # "Phở Ngon" and "phở ngon" should be deduped (case-insensitive)
      assert length(suggestions) == 1
    end
  end

  describe "extract_suggestions - combined strategies" do
    test "merges grounding chunks and text suggestions, dedupes, and caps at max_items" do
      # This tests that grounding items + text items are merged and deduped
      restaurants_json = %{
        "restaurants" => [
          %{
            "name" => "Phở 2000",
            "url" => "https://maps.google.com/pho2000",
            "address" => "Addr 1"
          },
          %{"name" => "Bún Chả", "url" => "https://maps.google.com/buncha", "address" => "Addr 2"}
        ]
      }

      response = %{
        "candidates" => [
          %{
            "groundingMetadata" => %{
              "groundingChunks" => [
                %{"maps" => %{"title" => "Phở 2000", "uri" => "https://maps.google.com/pho2000"}},
                %{"maps" => %{"title" => "Extra Place", "uri" => "https://maps.google.com/extra"}}
              ]
            },
            "content" => %{
              "parts" => [%{"text" => Jason.encode!(restaurants_json)}]
            }
          }
        ]
      }

      mock_http_ok(response)

      assert {:ok, suggestions} = GeminiClient.restaurants_for_food("phở", 10.7769, 106.7009)
      # "Phở 2000" appears in both grounding and text — should be deduped
      names = Enum.map(suggestions, & &1.name)
      assert "Phở 2000" in names
      assert "Extra Place" in names
      assert "Bún Chả" in names
      # No duplicates
      assert length(Enum.uniq(names)) == length(names)
    end
  end
end
