module Game
  class CreateGameDecks < Operation
    include DeckSteps

    def call(player:)
      player = step require_account(player)

      transaction do
        step lock_bank(player)
        created = step insert_game_decks(player)
        step publish(GameDecksCreated.new(data: { player_id: player.id }), stream_name: stream_name(player.id)) if created
        created
      end
    end

    class Silent < CreateGameDecks
      include Game::Silent
    end
  end
end
