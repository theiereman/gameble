module Game
  class AvatarChoicesBackfilled < RubyEventStore::Event
    STREAM = "Game::AvatarChoices$backfilled"
  end
end
