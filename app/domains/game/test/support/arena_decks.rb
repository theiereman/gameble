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

  def loadout_token(key) = Game::Loadouts::ALL.find { it.key == key }.token

  def pool_title(appid) = Game::DuelRules.arena::Pool.of(appid).title

  def sole_season_duel = Game::Duel.sole

  def draw_cheapest_first(duel)
    orders = %i[challenger opponent].index_with { |role| duel.snapshot(role).each_index.sort_by { [ duel.snapshot(role)[it][:cost], it ] } }
    duel.update_columns(challenger_draw_order: orders[:challenger], opponent_draw_order: orders[:opponent])
  end

  # Both seats play what the bot would, until the duel is over.
  def play_season_duel_out(duel, challenger:, opponent:)
    until duel.reload.state == "finished"
      board = duel.revealed_board
      { challenger:, opponent: }.each do |role, player|
        cards = Game::ArenaPlanner.new(board:, role:, random: Random.new(board.turn)).placements.map(&:to_h)
        Game::PlaceCards.new.call(player:, token: duel.token, turn: board.turn, cards:).value!
      end
    end
  end

  def rated_in_season(player, rating, wins: 0, losses: 0)
    Game::ArenaRating.create!(player_id: player.id, season: Game::SeasonDuels.season, rating:, wins:, losses:)
  end
end
