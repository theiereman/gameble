module Game
  class DeleteArenaDeck < Operation
    def call(player:, token:)
      player = step require_player(player)

      transaction do
        deck = ArenaDeck.where(player_id: player.id).lock.find_by(token: token.to_s)
        step(deck ? Success(deck) : Failure(:deck_not_found))

        deck.destroy!
        step publish(ArenaDeckDeleted.new(data: { player_id: player.id, deck_id: deck.id }), stream_name: stream_name(player.id))
        deck.name
      end
    end
  end
end
