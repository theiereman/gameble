module Game
  # What the screens that give a copy away say of it: the decks that field it, and those it would leave incomplete.
  module DeckTags
    Tag = Data.define(:names, :holes) do
      def decked? = names.any?
      def hole? = holes.any?
    end
    NONE = Tag.new(names: [].freeze, holes: [].freeze)

    def self.call(player)
      return {} if player.nil?

      names = DecksHolding.call(player)
      holes = holes_for(player, names.keys)
      names.to_h { |id, decks| [ id, Tag.new(names: decks, holes: holes.fetch(id, [])) ] }
    end

    def self.holes_for(player, card_season_ids)
      lasts = Holding.where(player_id: player.id, quantity: 1, card_season_id: card_season_ids).pluck(:card_season_id)
      return {} if lasts.empty?

      candidates = OwnedCandidates.call(player)
      complete = Deck.where(player_id: player.id).order(:created_at, :id).select { EffectiveDeck.complete?(EffectiveDeck.for(it, candidates)) }
      lasts.to_h do |id|
        without = candidates.reject { it.card_season_id == id }
        left = complete.select { |deck| EffectiveDeck.for(deck, candidates).include?(id) && !EffectiveDeck.complete?(EffectiveDeck.for(deck, without)) }
        [ id, left.map(&:name) ]
      end.reject { |_, deck_names| deck_names.empty? }
    end
  end
end
