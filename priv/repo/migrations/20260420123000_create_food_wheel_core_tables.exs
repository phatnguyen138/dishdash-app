defmodule FoodWheel.Repo.Migrations.CreateFoodWheelCoreTables do
  use Ecto.Migration

  def change do
    create table(:users, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:google_uid, :string, null: false)
      add(:email, :string)
      add(:display_name, :string)
      add(:photo_url, :text)
      add(:lat, :decimal)
      add(:lng, :decimal)
      add(:last_food, :string)
      add(:last_cuisine, :string)

      timestamps(type: :utc_datetime_usec)
    end

    create(unique_index(:users, [:google_uid]))

    create table(:matches, primary_key: false) do
      add(:id, :string, primary_key: true)
      add(:user_a_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false)
      add(:user_b_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false)

      add(:requested_by_user_id, references(:users, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:food, :string, null: false)
      add(:cuisine, :string, null: false)
      add(:status, :string, null: false)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:matches, [:user_a_id]))
    create(index(:matches, [:user_b_id]))
    create(index(:matches, [:requested_by_user_id]))
    create(index(:matches, [:status]))

    create table(:chats, primary_key: false) do
      add(:id, :string, primary_key: true)
      add(:last_message, :text)
      add(:updated_at, :utc_datetime_usec, null: false)
    end

    create table(:messages, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:chat_id, references(:chats, type: :string, on_delete: :delete_all), null: false)

      add(:sender_user_id, references(:users, type: :binary_id, on_delete: :nilify_all),
        null: false
      )

      add(:type, :string, null: false)
      add(:text, :text, null: false)
      add(:restaurant_name, :string)
      add(:restaurant_url, :text)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:messages, [:chat_id, :inserted_at]))
    create(index(:messages, [:sender_user_id]))

    create table(:journal_entries, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false)
      add(:restaurant_name, :string, null: false)
      add(:food_name, :string, null: false)
      add(:photo_url, :text)
      add(:rating, :integer, null: false)
      add(:notes, :text)
      add(:match_name, :string)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:journal_entries, [:user_id, :inserted_at]))
  end
end
