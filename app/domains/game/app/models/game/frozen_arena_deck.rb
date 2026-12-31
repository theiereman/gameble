module Game
  # The season deck a duel freezes for a player: the one they chose, else their most recently saved complete deck, as long
  # as they still own every game in it, else a loadout, which asks them to own nothing.
  module FrozenArenaDeck
    extend Dry::Monads[:result]

    Frozen = Data.define(:deck_token, :cards) do
      def recipe = nil
    end

    def self.for(player, deck_token: nil)
      loadout = Loadouts.find(deck_token)
      return Success(frozen(loadout.token, loadout.games)) if loadout

      decks = ArenaDecksOf.call(player)
      decks = decks.where(token: deck_token.to_s) if deck_token
      own = playable(player, decks)
      return Success(own) if own

      deck_token ? Failure(:deck_incomplete) : self.for(player, deck_token: Loadouts.default.token)
    end

    def self.playable(player, decks)
      pool = ArenaPool.by_card_id
      decks.each do |deck|
        next unless deck.complete? && deck.card_ids.all? { pool.key?(it) }

        held = HeldGames.call(player.id, card_ids: deck.card_ids)
        return frozen(deck.token, deck.card_ids.map { pool.fetch(it) }) if deck.card_ids.all? { held.key?(it) }
      end
      nil
    end

    def self.frozen(deck_token, pool_cards) = Frozen.new(deck_token:, cards: ArenaSnapshot.of(pool_cards))
    private_class_method :playable, :frozen
  end
end
