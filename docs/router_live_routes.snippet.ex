scope "/", FoodWheelWeb do
  pipe_through([:browser, :require_authenticated_user])

  live("/", WheelLive)
  live("/matches", MatchesLive)
  live("/chats", ChatsLive)
  live("/journal", JournalLive)
end
