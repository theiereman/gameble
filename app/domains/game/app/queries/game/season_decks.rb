module Game
  # A player's season decks as the screens list them: each with its games, how many of each family, and whether a
  # duel can freeze it now (fifteen games of the pool, every one still owned).
  module SeasonDecks
    NAME_LIMIT = ArenaDeck::NAME_LIMIT

    Deck = Data.define(:token, :name, :card_ids, :families, :usable) do
      def count = card_ids.size

      def complete? = count == DuelRules.arena::DECK_SIZE
    end

    def self.listing(player)
      decks = ArenaDecksOf.call(player).to_a
      pool = ArenaPool.by_card_id
      held = HeldGames.call(player.id, card_ids: decks.flat_map(&:card_ids).uniq)
      decks.map { |deck| listed(deck, pool, held) }
    end

    Loadout = Data.define(:key, :token, :card_ids, :families)

    def self.loadouts
      Loadouts::ALL.map do |loadout|
        games = loadout.games
        Loadout.new(key: loadout.key, token: loadout.token, card_ids: games.map(&:card_id), families: games.map(&:family).tally)
      end
    end

    def self.find(player, token) = ArenaDecksOf.find(player, token)&.then { |deck| listing(player).find { it.token == deck.token } }

    def self.chosen_token(player) = FrozenArenaDeck.for(player).value_or(nil)&.deck_token

    def self.limit = SaveArenaDeck::MOST_DECKS

    def self.room_left?(player) = ArenaDecksOf.call(player).count < limit

    def self.listed(deck, pool, held)
      usable = deck.complete? && deck.card_ids.all? { pool.key?(it) && held.key?(it) }
      Deck.new(token: deck.token, name: deck.name, card_ids: deck.card_ids, families: deck.card_ids.filter_map { pool[it]&.family }.tally, usable:)
    end
    private_class_method :listed
  end
end
