module Game
  class RebuildGameDecks < Operation
    include DeckSteps

    Rebuilt = Data.define(:recipes, :over_budget)

    def call(player:)
      player = step require_account(player)

      transaction do
        step lock_bank(player)
        rebuilt = rebuild(player)
        step publish(GameDecksRebuilt.new(data: { player_id: player.id, recipes: rebuilt }), stream_name: stream_name(player.id)) if rebuilt.any?
        Rebuilt.new(recipes: rebuilt, over_budget: PlayerDecks.listing(player).select(&:over_budget))
      end
    end

    private

    def rebuild(player)
      candidates = OwnedCandidates.call(player)
      by_id = candidates.index_by(&:card_season_id)
      Deck.where(player_id: player.id, edited_at: nil).where.not(recipe: nil).order(:id).lock.filter_map do |deck|
        ids = DeckBuilder.call(deck.recipe, candidates)
        next if ids.empty? || DeckCard.where(deck_id: deck.id).pluck(:card_season_id).sort == ids

        DeckCard.where(deck_id: deck.id).delete_all
        write_game_deck_cards(deck, ids, by_id)
        deck.recipe
      end
    end
  end
end
