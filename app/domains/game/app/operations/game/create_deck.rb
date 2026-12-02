module Game
  class CreateDeck < Operation
    include DeckSteps

    DEFAULT_NAME = "Deck %d".freeze

    # With a recipe or a copy the deck is stocked and holds its own cards; with neither it is empty.
    def call(player:, recipe: nil, copy: nil, name: nil)
      player = step require_player(player)
      name = step chosen_name(name)

      transaction do
        step lock_bank(player)
        step room_left(player)
        stock = step stocked(player, recipe, copy)
        name ||= stock ? stock.name : default_name(player)
        deck = Deck.create!(player_id: player.id, name: free_deck_name(player, name), edited_at: (Time.current if stock))
        stock&.places&.each { |slot, candidate| DeckCard.create!(deck_id: deck.id, card_season_id: candidate.card_season_id, card_id: candidate.card_id, slot:) }
        step deck_published(DeckCreated, player, deck)
        deck
      end
    end

    private

    Stock = Data.define(:name, :places)

    def chosen_name(name)
      return Success(nil) if name.nil? || (name.is_a?(String) && VisibleName.call(name).empty?)

      clean_deck_name(name)
    end

    def room_left(player)
      Deck.where(player_id: player.id).count < Capacity.limit(player, :deck) ? Success() : Failure(:too_many_decks)
    end

    def stocked(player, recipe, copy)
      return Success(nil) unless recipe || copy

      candidates = OwnedCandidates.call(player)
      recipe ? recipe_stock(recipe.to_s, candidates) : copy_stock(player, copy, candidates)
    end

    def recipe_stock(recipe, candidates)
      ids = Deck::RECIPES.include?(recipe) ? DeckBuilder.call(recipe, candidates) : []
      return Failure(:no_deck) if ids.empty?

      Success(Stock.new(name: I18n.t("decks.game.#{recipe}"), places: placed(ids.each_with_index.to_h { |id, index| [ index + 1, id ] }, candidates)))
    end

    def copy_stock(player, token, candidates)
      source = Deck.where(player_id: player.id).find_by(token:) if token.is_a?(String)
      return Failure(:deck_not_found) unless source

      ids = Deck::SLOTS.zip(EffectiveDeck.for(source, candidates)).to_h.compact
      return Failure(:no_deck) if ids.empty?

      Success(Stock.new(name: source.name, places: placed(ids, candidates)))
    end

    def placed(ids, candidates)
      by_id = candidates.index_by(&:card_season_id)
      ids.transform_values { by_id.fetch(it) }
    end

    def default_name(player)
      used = Deck.where(player_id: player.id).pluck(Arel.sql("lower(name)")).to_set
      format(DEFAULT_NAME, (1..).find { !used.include?(format(DEFAULT_NAME, it).downcase) })
    end
  end
end
