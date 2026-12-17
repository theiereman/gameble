module Game
  # The season deck a duel freezes for a player: the one they chose, else their most recently saved complete deck,
  # as long as they still own every game in it.
  module FrozenArenaDeck
    extend Dry::Monads[:result]

    Frozen = Data.define(:deck_token, :cards) do
      def recipe = nil
    end

    def self.for(player, deck_token: nil)
      decks = ArenaDecksOf.call(player)
      decks = decks.where(token: deck_token.to_s) if deck_token
      pool = ArenaPool.by_card_id
      decks.each do |deck|
        next unless deck.complete? && deck.card_ids.all? { pool.key?(it) }

        held = HeldGames.call(player.id, card_ids: deck.card_ids)
        next unless deck.card_ids.all? { held.key?(it) }

        return Success(Frozen.new(deck_token: deck.token, cards: ArenaSnapshot.of(deck.card_ids.map { pool.fetch(it) })))
      end
      Failure(:deck_incomplete)
    end
  end
end
