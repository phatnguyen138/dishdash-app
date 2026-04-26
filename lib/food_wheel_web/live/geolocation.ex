defmodule FoodWheelWeb.Geolocation do
  import Phoenix.Component, only: [assign: 2, assign: 3]

  def on_mount(:default, _params, _session, socket) do
    if Map.has_key?(socket.assigns, :coords) do
      {:cont, socket}
    else
      {:cont, assign(socket, :coords, %{lat: 10.7769, lng: 106.7009})}
    end
  end

  def handle_event("geolocation", %{"lat" => lat, "lng" => lng}, socket) do
    {:noreply,
     assign(socket, :coords, %{
       lat: String.to_float(lat),
       lng: String.to_float(lng)
     })}
  end
end
