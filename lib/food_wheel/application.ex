defmodule FoodWheel.Application do
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      FoodWheelWeb.Telemetry,
      FoodWheel.Repo,
      {DNSCluster, query: Application.get_env(:food_wheel, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: FoodWheel.PubSub},
      {Finch, name: FoodWheel.Finch},
      FoodWheelWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: FoodWheel.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def config_change(changed, _new, removed) do
    FoodWheelWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
