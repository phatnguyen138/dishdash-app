defmodule FoodWheel.Wheel do
  @moduledoc """
  Wheel domain behavior preserved from MVP.
  """

  @type item :: %{name: String.t(), color: String.t()}

  @spec cuisines() :: %{required(String.t()) => [item()]}
  def cuisines do
    %{
      "Vietnamese" => [
        %{name: "Phở Bò", color: "#FF5E5E"},
        %{name: "Bún Đậu", color: "#4ECDC4"},
        %{name: "Cơm Tấm", color: "#FFD93D"},
        %{name: "Bánh Mì", color: "#1A535C"},
        %{name: "Gỏi Cuốn", color: "#FF9F1C"},
        %{name: "Bún Bò Huế", color: "#A29BFE"}
      ],
      "Japanese" => [
        %{name: "Sushi", color: "#FF7675"},
        %{name: "Ramen", color: "#FAB1A0"},
        %{name: "Sashimi", color: "#00CEC9"},
        %{name: "Udon", color: "#74B9FF"},
        %{name: "Takoyaki", color: "#A29BFE"},
        %{name: "Tempura", color: "#FFEAA7"}
      ],
      "Korean" => [
        %{name: "Kimchi", color: "#FF5E5E"},
        %{name: "Bibimbap", color: "#4ECDC4"},
        %{name: "K-BBQ", color: "#FFD93D"},
        %{name: "Tokbokki", color: "#1A535C"},
        %{name: "Kimbap", color: "#FF9F1C"},
        %{name: "Jajangmyeon", color: "#A29BFE"}
      ],
      "Chinese" => [
        %{name: "Dim Sum", color: "#FF7675"},
        %{name: "Vịt Quay", color: "#FAB1A0"},
        %{name: "Mì Hoành Thánh", color: "#00CEC9"},
        %{name: "Đậu Phụ Tứ Xuyên", color: "#74B9FF"},
        %{name: "Bánh Bao", color: "#A29BFE"},
        %{name: "Lẩu Tứ Xuyên", color: "#FFEAA7"}
      ],
      "Thai" => [
        %{name: "Pad Thai", color: "#E17055"},
        %{name: "Tom Yum", color: "#FDCB6E"},
        %{name: "Som Tum", color: "#D63031"},
        %{name: "Cà Ri Xanh", color: "#00B894"},
        %{name: "Xôi Xoài", color: "#6C5CE7"},
        %{name: "Trà Sữa Thái", color: "#B2BEC3"}
      ],
      "Italian" => [
        %{name: "Pizza", color: "#E17055"},
        %{name: "Pasta", color: "#FDCB6E"},
        %{name: "Lasagna", color: "#D63031"},
        %{name: "Risotto", color: "#00B894"},
        %{name: "Gelato", color: "#6C5CE7"},
        %{name: "Tiramisu", color: "#B2BEC3"}
      ],
      "Fast Food" => [
        %{name: "Burger", color: "#FF9F43"},
        %{name: "Gà Rán", color: "#EE5253"},
        %{name: "Pizza", color: "#F368E0"},
        %{name: "Taco", color: "#10AC84"},
        %{name: "Hot Dog", color: "#54A0FF"},
        %{name: "Sandwich", color: "#5F27CD"}
      ],
      "Dessert" => [
        %{name: "Chè Thái", color: "#FF9F43"},
        %{name: "Bánh Flan", color: "#EE5253"},
        %{name: "Kem Trái Cây", color: "#F368E0"},
        %{name: "Sữa Chua", color: "#10AC84"},
        %{name: "Trà Sữa", color: "#54A0FF"},
        %{name: "Bánh Ngọt", color: "#5F27CD"}
      ]
    }
  end

  @spec cuisine_names() :: [String.t()]
  def cuisine_names do
    Map.keys(cuisines())
  end

  @spec items_for(String.t()) :: [item()]
  def items_for(cuisine) do
    Map.get(cuisines(), cuisine, Map.fetch!(cuisines(), "Vietnamese"))
  end

  @spec winning_index(integer()) :: non_neg_integer()
  def winning_index(extra_degrees) do
    actual = rem(extra_degrees, 360)
    div(rem(rem(360 - actual, 360) + 33, 360), 60)
  end

  @spec winner(String.t(), integer()) :: item()
  def winner(cuisine, extra_degrees) do
    items = items_for(cuisine)
    Enum.at(items, winning_index(extra_degrees), hd(items))
  end
end
