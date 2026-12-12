module Game
  # The decks that field each of a player's editions, read through EffectiveDeck so a stand-in edition counts, oldest deck first.
  module DecksHolding
    def self.call(player, card_season_ids = nil)
      return {} if player.nil? || card_season_ids&.empty?

      candidates = OwnedCandidates.call(player)
      names = {}
      Deck.where(player_id: player.id).order(:created_at, :id).each do |deck|
        EffectiveDeck.for(deck, candidates).compact.each { (names[it] ||= []) << deck.name }
      end
      card_season_ids ? names.slice(*card_season_ids) : names
    end
  end
end
