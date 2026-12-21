module ArenaDecks
  # The catalog editions of the season pool's games, made once per test: Steam appid => card-season id.
  def arena_editions(appids)
    @arena_editions ||= {}
    missing = appids - @arena_editions.keys
    if missing.any?
      _season, ids = published_cards(missing.size)
      missing.zip(ids).each do |appid, id|
        give_source_key(id, Game::ArenaPool.source_key(appid))
        @arena_editions[appid] = id
      end
    end
    @arena_editions.slice(*appids)
  end

  def pool_appids(count = Game::DuelRules.arena::DECK_SIZE, family: nil)
    entries = Game::DuelRules.arena::Pool.entries
    entries = entries.select { it.family == family } if family
    entries.first(count).map(&:appid)
  end

  # A complete season deck of `player`, who holds an edition of each of its games; the deck.
  def arena_deck_of(player, name: "Season deck", appids: pool_appids)
    ids = arena_editions(appids).values
    hold_all(player, ids)
    Game::SaveArenaDeck.new.call(player:, name:, card_ids: ids.map { card_of(it) }).value!
  end

  def rated_in_season(player, rating, wins: 0, losses: 0)
    Game::ArenaRating.create!(player_id: player.id, season: Game::SeasonDuels.season, rating:, wins:, losses:)
  end
end
