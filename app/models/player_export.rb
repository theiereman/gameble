class PlayerExport
  def initialize(player, locale:, now: Time.current)
    @player = player
    @locale = locale
    @now = now
  end

  def exported_at
    @now
  end

  def self.filename(exported_at)
    "gameble-export-#{exported_at.utc.to_date.iso8601}.json"
  end

  def filename
    self.class.filename(@now)
  end

  def to_h
    {
      exportedAt: time(@now),
      profile:,
      identities: accounts.identities.map { { provider: it.provider, createdAt: time(it.created_at) } },
      collection:,
      showcase:,
      packs:,
      dailyBonusDays: game.daily_bonus_days.map(&:iso8601),
      goalRewardWeeks: game.goal_reward_weeks.map(&:iso8601),
      weeklyContributions: game.contributions.map { { week: it.week_start.iso8601, openings: it.openings } },
      setTiers: game.set_tiers.map do
        { season: it.season_number, kind: it.kind, key: it.key, tier: it.tier, reachedBy: it.reached_by, reachedAt: time(it.reached_at) }
      end,
      firstDiscoveries: game.discoveries.map { { card: card(it.card_season_id), discoveredAt: time(it.discovered_at) } },
      feedEntries: game.feed_entries.map { feed_entry(it) },
      feedReactions: game.reactions.map { { reaction: it.kind, entry: it.entry_token, entryKind: it.entry_kind, reactedAt: time(it.reacted_at) } },
      achievements: game.unlocks.map { { achievement: it.achievement, unlockedAt: time(it.unlocked_at) } },
      serviceGrades: game.services.grades.map { { service: it.service, grade: it.grade, reachedAt: time(it.reached_at) } },
      serviceStandings: game.services.standings.map { { service: it.service, figure: it.figure, percentile: it.percentile, updatedAt: time(it.updated_at) } },
      serviceSnapshots: game.services.snapshots.map { { week: it.week_start.iso8601, service: it.service, figure: it.figure, percentile: it.percentile } },
      committeeSeats: game.services.seats.map { { service: it.service, season: it.season_number } },
      promotionNotices: game.services.promotion_notices.map { { service: it.service, grade: it.grade, createdAt: time(it.created_at) } },
      seatNotices: game.services.seat_notices.map { { season: it.season_number, createdAt: time(it.created_at) } },
      pioneerWeeks: game.services.pioneer_weeks.map(&:iso8601),
      cardBacks: card_backs,
      menuTheme: game.menu_theme || Game::MenuThemes::DEFAULT,
      friends: { count: game.friend_count },
      pendingInvitations: { received: game.invitations.received, sent: game.invitations.sent },
      squad:,
      missions: game.missions.map do
        { mission: it.mission, (it.weekly ? :week : :day) => it.period_start.iso8601, completedAt: time(it.completed_at), capsule: it.capsule_token }.compact
      end,
      squadWars: game.squad_wars.map do
        { startsAt: time(it.starts_at), endsAt: time(it.ends_at), squad: it.squad_name, leftAt: time(it.left_at), outcome: it.outcome, capsule: it.capsule_token }.compact
      end,
      messages: game.messages.map { { trade: it.trade_token, body: it.body, sentAt: time(it.sent_at) } },
      squadInvitations: game.squad_invitations.map do
        { direction: it.direction, squad: it.squad_name, status: it.status, sentAt: time(it.sent_at), expiresAt: time(it.expires_at) }
      end,
      trades:,
      customSets: custom_sets,
      followedSets: game.followed_sets.map { { token: it.token, name: it.name, followedAt: time(it.followed_at) } },
      steamLibrary: steam_library,
      goals: game.goals.map do
        { position: it.position, setKind: it.set_kind, setKey: it.set_key, customSet: it.custom_set_token, createdAt: time(it.created_at) }.compact
      end,
      goalsCompleted: game.markers.goals_completed,
      profilesViewed: game.markers.profiles_viewed,
      profileVisitsReceived: game.markers.profile_visits,
      linksOpened: { sourceCode: time(game.markers.source_code_opened_at), support: time(game.markers.support_opened_at) }.compact,
      codeContributionGrantedAt: time(game.markers.code_contribution_at),
      discordMemberAt: time(game.markers.discord_member_at),
      supporterGrantedAt: time(game.markers.supporter_at),
      decks: game.decks.map { { name: it.name, cards: it.card_season_ids.filter_map { card(it) } } },
      seasonDecks: game.season.decks.map { { name: it.name, games: set_games(it.card_ids) } },
      seasonRatings: game.season.ratings.map { { season: it.season, rating: it.rating, wins: it.wins, losses: it.losses, draws: it.draws } },
      duels:,
      ongoingDuels: ongoing_duels,
      wallet: { available: game.market.wallet.available, committed: game.market.wallet.committed },
      picoinEntries: game.market.entries.map { picoin_entry(it) },
      listings: game.market.listings.map { listing(it) },
      bids: game.market.bids.map { bid(it) },
      buyOrders: game.market.orders.map { buy_order(it) },
      salesToOrders: game.market.sales_to_orders.map { { card: card(it.card_season_id), price: it.price, soldAt: time(it.served_at) } },
      archivePurchases: game.market.archive_purchases.map { { card: card(it.card_season_id), price: it.price, boughtAt: time(it.created_at) } },
      boughtSlots: game.bought_slots.map { { kind: it.kind, bought: it.bought } },
      dailyPixelPlays: game.daily_pixel_plays.map do
        { puzzleDate: it.puzzle_date.iso8601, attempts: it.attempts, foundAt: time(it.found_at), finishedAt: time(it.finished_at), capsuleGranted: it.capsule_granted }
      end,
      reportsFiled: accounts.reports_filed.map do
        { reason: it.reason, subject: it.subject_kind, text: it.subject_text, createdAt: time(it.created_at) }.compact
      end,
      reportsReceived: accounts.reports_received.map do
        { reason: it.reason, createdAt: time(it.created_at), handledAt: time(it.handled_at) }
      end,
      moderationDecisions: accounts.decisions.map { { kind: it.kind, createdAt: time(it.created_at), reason: it.reason } }
    }
  end

  private
    def accounts
      @accounts ||= Accounts::ExportOf.call(@player)
    end

    def game
      @game ||= Game::ExportOf.call(@player, now: @now)
    end

    def views
      @views ||= Catalog::CardViews.call(game.card_season_ids, locale: @locale)
    end

    def profile
      profile = accounts.profile
      { steamId: profile.steam_id, personaName: profile.persona_name, visibility: profile.visibility,
        reducedMotion: profile.reduced_motion, steamLibrarySync: profile.steam_library_sync, friendCode: game.friend_code,
        createdAt: time(profile.created_at), lastSeenAt: time(profile.last_seen_at),
        lastExportedAt: time(profile.last_exported_at) }
    end

    def collection
      game.held_cards.filter_map do |held|
        view = views[held.card_season_id]
        next unless view

        { slug: view.id, season: view.season_number, title: view.title, quantity: held.quantity,
          lastGainedAt: time(held.last_gained_at) }
      end
    end

    def showcase
      game.showcase.filter_map { |entry| card(entry.card_season_id)&.merge(position: entry.position) }
    end

    def packs
      game.packs.map do |pack|
        { token: pack.token, kind: pack.kind, season: pack.season_number, cardBack: pack.card_back, cardBackSeason: pack.card_back_season,
          availableAt: time(pack.available_at), openedAt: time(pack.opened_at), revealMode: pack.reveal_mode,
          cards: pack.card_season_ids.filter_map { card(it) } }
      end
    end

    def squad
      squad = game.squad
      squad && { name: squad.name, role: squad.role, joinedAt: time(squad.joined_at), visibility: squad.visibility,
        crest: squad.crest.transform_keys { it.to_s.delete_prefix("crest_").camelize(:lower) } }
    end

    def duels
      game.duels.map do |duel|
        { endedAt: time(duel.ended_at), score: duel.score, opponentScore: duel.opponent_score, result: duel.result,
          rounds: duel.rounds.map { duel_round(it) }, rulesVersion: duel.rules_version, mode: duel.mode, ending: duel.ending,
          turns: duel.turns.map { duel_turn(it) }, stakes: duel_stakes(duel.stakes) }
      end
    end

    def duel_turn(turn)
      { number: turn.number, you: placements(turn.yours), opponent: placements(turn.theirs) }
    end

    def placements(placed)
      placed&.map { { card: it.card_id ? set_game_faces[it.card_id] : card(it.card_season_id), lane: it.lane } }
    end

    def duel_stakes(stakes)
      stakes.map { { byYou: it.by_you, card: card(it.card_season_id), quantity: it.quantity } }
    end

    def ongoing_duels
      game.ongoing_duels.map { ongoing_duel(it) } + game.season.ongoing_duels.map { ongoing_season_duel(it) }
    end

    def ongoing_season_duel(duel)
      { turn: duel.turn, you: { score: duel.yours.score, hand: set_games(duel.yours.hand), placed: placements(duel.placed) },
        opponent: { score: duel.theirs.score, cardsInHand: duel.theirs.cards_in_hand }, journal: duel.turns.reverse.map { duel_turn(it) },
        stakes: duel_stakes(duel.stakes) }
    end

    def ongoing_duel(ongoing)
      view = ongoing.view
      face = ->(key, it) { { card: card(ongoing.cards.fetch([ key, it.index ])), attack: it.attack, defence: it.defence } }
      placed = ->(key, placements) { placements&.map { face.call(key, it.card).merge(lane: it.lane) } }
      side = ->(key, seat) { { score: seat.score, cardsOut: seat.cards_out, hand: seat.hand.map { face.call(key, it) } } }
      { turn: view.turn, you: side.call(:mine, view.mine).merge(placed: placed.call(:mine, view.committed)), opponent: side.call(:theirs, view.theirs),
        journal: view.turns.reverse.map { { number: it.number, you: placed.call(:mine, it.mine), opponent: placed.call(:theirs, it.theirs) } },
        stakes: duel_stakes(ongoing.stakes) }
    end

    def duel_round(round)
      { number: round.number, calledByYou: round.called, card: card(round.card_season_id), opponentCard: card(round.opponent_card_season_id),
        stat: round.stat, direction: round.direction, value: round.value, opponentValue: round.opponent_value, outcome: round.outcome,
        playedAutomatically: round.automatic, opponentPlayedAutomatically: round.opponent_automatic }
    end

    def card_backs
      { active: game.card_backs.active, activeSeason: game.card_backs.active_season,
        unlocked: game.card_backs.unlocks.map { { back: it.back, unlockedAt: time(it.unlocked_at) } } }
    end

    def trades
      game.trades.map do |trade|
        { status: trade.status, proposedAt: time(trade.proposed_at), closedAt: time(trade.closed_at), lastOpenedAt: time(trade.last_opened_at),
          offered: trade.offered.filter_map { |line| card(line.card_season_id)&.merge(quantity: line.quantity) } }
      end
    end

    def custom_sets
      game.custom_sets.map do |custom_set|
        { token: custom_set.token, name: custom_set.name, kind: custom_set.kind, createdAt: time(custom_set.created_at),
          sharedAt: time(custom_set.shared_at), games: set_games(custom_set.card_ids) }
      end
    end

    def steam_library
      library = game.steam_library
      library && { token: library.token, createdAt: time(library.created_at), syncedAt: time(library.synced_at),
        notSharedSince: time(library.library_private_since), games: set_games(library.card_ids) }
    end

    def set_games(card_ids)
      card_ids.filter_map { set_game_faces[it] }
    end

    def set_game_faces
      @set_game_faces ||= begin
        card_ids = game.custom_sets.flat_map(&:card_ids) + Array(game.steam_library&.card_ids) + game.season_card_ids
        faces = Catalog::LatestPublishedCardSeasons.call(card_ids)
        faced = Catalog::CardViews.call(faces.values, locale: @locale)
        faces.transform_values { |card_season_id| faced[card_season_id] }.compact.transform_values { { slug: it.id, title: it.title } }
      end
    end

    def picoin_entry(entry)
      { kind: entry.kind, availableDelta: entry.available_delta, committedDelta: entry.committed_delta, listing: entry.listing_token, order: entry.order_token,
        at: time(entry.created_at) }
    end

    def buy_order(order)
      { token: order.token, game: order.card_slug, status: order.status, price: order.price, placedAt: time(order.created_at),
        expiresAt: time(order.expires_at), servedCard: order.served_card_season_id && card(order.served_card_season_id), servedAt: time(order.served_at) }
    end

    def listing(listing)
      { token: listing.token, card: card(listing.card_season_id), status: listing.status, startingPrice: listing.starting_price,
        currentPrice: listing.current_price, finalPrice: listing.final_price, durationHours: listing.duration_hours,
        listedAt: time(listing.created_at), endsAt: time(listing.ends_at), soldAt: time(listing.sold_at) }
    end

    def bid(bid)
      { listing: bid.listing_token, maximum: bid.maximum, priceAfter: bid.price_after, outcome: bid.outcome, placedAt: time(bid.created_at) }
    end

    def feed_entry(entry)
      if entry.kind == "set"
        set = entry.set && { season: entry.set.season_number, kind: entry.set.kind, key: entry.set.key }
        { kind: entry.kind, set:, tier: entry.tier, count: entry.set_count, occurredAt: time(entry.occurred_at) }
      elsif entry.kind == "promotion"
        { kind: entry.kind, service: entry.service, grade: entry.grade, occurredAt: time(entry.occurred_at) }
      else
        { kind: entry.kind, card: card(entry.card_season_id), occurredAt: time(entry.occurred_at) }
      end
    end

    def card(card_season_id)
      view = views[card_season_id]
      view && { slug: view.id, season: view.season_number }
    end

    def time(value)
      value&.utc&.iso8601
    end
end
