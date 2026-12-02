module Game
  # Ends the alpha decks of one player: their reservations are released, the decks deleted, the three game decks created.
  class ReplaceAlphaDecks < Operation
    include DeckSteps

    def call(player:)
      player = step require_account(player)

      transaction do
        step lock_bank(player)
        skipped = ReleaseDeckReservations.call(player.id)
        Deck.where(player_id: player.id, recipe: nil).delete_all
        created = step insert_game_decks(player)
        step publish(GameDecksCreated.new(data: { player_id: player.id }), stream_name: stream_name(player.id)) if created
        skipped
      end
    end
  end
end
