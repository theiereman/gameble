module Game
  # Writes a season duel deck: up to fifteen games of the season pool, each once, a single legendary, every one owned in some edition.
  class SaveArenaDeck < Operation
    MOST_DECKS = 5
    DEFAULT_NAME = "Deck %d".freeze

    def call(player:, name:, card_ids:, token: nil)
      player = step require_player(player)
      card_ids = step listed(card_ids)
      name = step chosen_name(name)

      transaction do
        step lock_bank(player)
        deck = token.nil? ? nil : step(locked_deck(player, token))
        step room_left(player) unless deck
        step admitted(player, card_ids)
        deck = written(player, deck, name, card_ids)
        step publish(ArenaDeckSaved.new(data: { player_id: player.id, deck_id: deck.id }), stream_name: stream_name(player.id))
        deck
      end
    end

    private

    def listed(card_ids)
      return Failure(:place_not_found) unless card_ids.is_a?(Array) && card_ids.all?(Integer)
      return Failure(:game_already_in_deck) unless card_ids.uniq.size == card_ids.size

      card_ids.size <= DuelRules.arena::DECK_SIZE ? Success(card_ids) : Failure(:deck_too_large)
    end

    def chosen_name(name)
      return Success(nil) unless name.is_a?(String) && VisibleName.call(name).present?

      name = VisibleName.call(name)
      name.length > ArenaDeck::NAME_LIMIT ? Failure(:deck_name_too_long) : Success(name)
    end

    def locked_deck(player, token)
      deck = ArenaDeck.where(player_id: player.id).lock.find_by(token:) if token.is_a?(String)
      deck ? Success(deck) : Failure(:deck_not_found)
    end

    def room_left(player) = ArenaDeck.where(player_id: player.id).count < MOST_DECKS ? Success() : Failure(:too_many_decks)

    def admitted(player, card_ids)
      pool = ArenaPool.by_card_id
      return Failure(:not_in_pool) unless card_ids.all? { pool.key?(it) }

      held = HeldGames.call(player.id, card_ids:)
      return Failure(:card_not_owned) unless card_ids.all? { held.key?(it) }

      DuelRules.arena.too_many_legendaries?(pool.values_at(*card_ids)) ? Failure(:too_many_legendaries) : Success()
    end

    def written(player, deck, name, card_ids)
      deck ||= ArenaDeck.new(player_id: player.id)
      deck.update!(name: free_name(player, name || deck.name || default_name(player), deck), card_ids:)
      deck
    end

    def default_name(player)
      used = ArenaDeck.where(player_id: player.id).pluck(Arel.sql("lower(name)")).to_set
      format(DEFAULT_NAME, (1..).find { !used.include?(format(DEFAULT_NAME, it).downcase) })
    end

    def free_name(player, name, deck)
      taken = ArenaDeck.where(player_id: player.id).where.not(id: deck.id).pluck(Arel.sql("lower(name)")).to_set
      return name unless taken.include?(name.downcase)

      (2..).lazy.map { |number| "#{name.first(ArenaDeck::NAME_LIMIT - number.to_s.length - 1).rstrip} #{number}" }
        .find { !taken.include?(it.downcase) }
    end
  end
end
