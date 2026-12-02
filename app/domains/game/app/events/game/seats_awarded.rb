module Game
  class SeatsAwarded < RubyEventStore::Event
    STREAM = "Game::Services$seats"
  end
end
