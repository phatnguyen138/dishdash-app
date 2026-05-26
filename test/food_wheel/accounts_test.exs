defmodule FoodWheel.AccountsTest do
  use ExUnit.Case, async: true

  alias FoodWheel.Accounts
  alias FoodWheel.Accounts.User
  alias FoodWheel.Repo

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
  end

  describe "update_location/2" do
    test "updates user latitude and longitude" do
      {:ok, user} =
        Repo.insert(%User{
          google_uid: "test_google_uid_#{System.unique_integer([:positive])}",
          email: "test@example.com",
          display_name: "Test User"
        })

      assert {:ok, updated_user} =
               Accounts.update_location(user, %{lat: 10.1234, lng: 106.5678})

      assert Decimal.to_float(updated_user.lat) == 10.1234
      assert Decimal.to_float(updated_user.lng) == 106.5678
    end

    test "returns error for invalid coordinates" do
      {:ok, user} =
        Repo.insert(%User{
          google_uid: "test_google_uid_#{System.unique_integer([:positive])}",
          email: "test@example.com",
          display_name: "Test User"
        })

      assert {:error, %Ecto.Changeset{}} =
               Accounts.update_location(user, %{lat: "invalid", lng: "also_invalid"})
    end
  end
end
