module Game
  module DeckSteps
    Placed = Data.define(:slot, :count)

    private

    def clean_deck_name(name)
      name = VisibleName.call(name)
      if name.empty?
        Failure(:deck_name_required)
      elsif name.length > Deck::NAME_LIMIT
        Failure(:deck_name_too_long)
      else
        Success(name)
      end
    end

    def free_deck_name(player, name, except: nil)
      others = Deck.where(player_id: player.id)
      others = others.where.not(id: except.id) if except
      taken = others.pluck(Arel.sql("lower(name)")).to_set
      return name unless taken.include?(name.downcase)

      (2..).lazy.map { |number| suffixed(name, number) }.find { !taken.include?(it.downcase) }
    end

    def suffixed(name, number)
      suffix = " #{number}"
      "#{name.first(Deck::NAME_LIMIT - suffix.length).rstrip}#{suffix}"
    end

    def locked_deck(player, token)
      deck = Deck.where(player_id: player.id).lock.find_by(token:) if token.is_a?(String)
      deck ? Success(deck) : Failure(:deck_not_found)
    end

    def locked_cards(deck)
      DeckCard.where(deck_id: deck.id).order(:id).lock.to_a
    end

    def owned(holding)
      holding && holding.quantity.positive? ? Success() : Failure(:card_not_owned)
    end

    def ranked(card_season_id)
      Catalog::CardSeason.where(id: card_season_id).where.not(duel_attack: nil).exists? ? Success() : Failure(:not_yet_ranked)
    end

    def game_not_in(cards, card_id)
      cards.any? { it.card_id == card_id } ? Failure(:game_already_in_deck) : Success()
    end

    def room_in(cards)
      cards.size < Deck::SLOTS.size ? Success() : Failure(:deck_full)
    end

    def insert_game_decks(player)
      return Success(false) if Deck.where(player_id: player.id).exists?

      Deck::RECIPES.each { |recipe| Deck.create!(player_id: player.id, name: I18n.t("decks.game.#{recipe}"), recipe:) }
      Success(true)
    end

    def deck_published(event, player, deck, **data)
      publish(event.new(data: { player_id: player.id, deck_id: deck.id, **data }), stream_name: stream_name(player.id))
    end
  end
end
