module Game
  module ExportOf
    HeldCard = Data.define(:card_season_id, :quantity, :last_gained_at)
    ShowcaseCard = Data.define(:card_season_id, :position)
    PackRow = Data.define(:token, :kind, :season_number, :card_back, :card_back_season, :available_at, :opened_at, :reveal_mode, :card_season_ids)
    Contribution = Data.define(:week_start, :openings)
    ReachedTier = Data.define(:season_number, :kind, :key, :tier, :reached_by, :reached_at)
    Discovery = Data.define(:card_season_id, :discovered_at)
    SetRef = Data.define(:season_number, :kind, :key)
    Entry = Data.define(:kind, :card_season_id, :occurred_at, :set, :tier, :set_count, :service, :grade) do
      def initialize(kind:, card_season_id:, occurred_at:, set: nil, tier: nil, set_count: nil, service: nil, grade: nil) = super
    end
    ReactionRow = Data.define(:kind, :entry_token, :entry_kind, :reacted_at)
    Unlock = Data.define(:achievement, :unlocked_at)
    BackUnlock = Data.define(:back, :unlocked_at)
    CardBackChoice = Data.define(:active, :active_season, :unlocks)
    Line = Data.define(:card_season_id, :quantity)
    TradeRow = Data.define(:status, :proposed_at, :closed_at, :offered)
    Invitations = Data.define(:received, :sent)
    CustomSetRow = Data.define(:token, :name, :kind, :created_at, :card_ids)
    LibraryRow = Data.define(:token, :created_at, :synced_at, :library_private_since, :card_ids)
    GoalRow = Data.define(:position, :set_kind, :set_key, :custom_set_token, :created_at)
    DeckRow = Data.define(:name, :card_season_ids)
    DuelRoundRow = Data.define(:number, :called, :card_season_id, :opponent_card_season_id, :stat, :direction, :value, :opponent_value,
      :outcome, :automatic, :opponent_automatic)
    DuelRow = Data.define(:ended_at, :score, :opponent_score, :result, :rounds) do
      def card_season_ids = rounds.flat_map { [ it.card_season_id, it.opponent_card_season_id ] }
    end

    Markers = Data.define(:profiles_viewed, :profile_visits, :goals_completed, :source_code_opened_at, :support_opened_at, :code_contribution_at, :discord_member_at, :supporter_at)

    Result = Data.define(:friend_code, :held_cards, :showcase, :packs, :daily_bonus_days, :goal_reward_weeks, :contributions,
      :set_tiers, :discoveries, :feed_entries, :reactions, :unlocks, :card_backs, :friend_count, :invitations, :trades, :custom_sets, :steam_library, :goals, :markers, :decks, :duels, :market) do
      def card_season_ids
        (held_cards.map(&:card_season_id) + showcase.map(&:card_season_id) + packs.flat_map(&:card_season_ids) + discoveries.map(&:card_season_id) +
          feed_entries.filter_map(&:card_season_id) + trades.flat_map { |trade| trade.offered.map(&:card_season_id) } + decks.flat_map(&:card_season_ids) + duels.flat_map(&:card_season_ids) +
          market.card_season_ids).uniq
      end
    end

    def self.call(player, now: Time.current)
      invitations = InvitationsOf.call(player)
      Result.new(
        friend_code: FriendCodeOf.call(player),
        held_cards: held_cards(player),
        showcase: showcase(player),
        packs: packs(player),
        daily_bonus_days: DailyBonusClaim.where(player_id: player.id).order(:day).pluck(:day),
        goal_reward_weeks: GoalReward.where(player_id: player.id).order(:week_start).pluck(:week_start),
        contributions: WeeklyContribution.where(player_id: player.id).order(:week_start)
          .pluck(:week_start, :openings).map { |week_start, openings| Contribution.new(week_start:, openings:) },
        set_tiers: set_tiers(player),
        discoveries: FirstDiscovery.where(player_id: player.id).order(:discovered_at, :card_season_id)
          .pluck(:card_season_id, :discovered_at).map { |id, at| Discovery.new(card_season_id: id, discovered_at: at) },
        feed_entries: feed_entries(player),
        reactions: reactions(player),
        unlocks: AchievementUnlock.where(player_id: player.id).order(:unlocked_at, :achievement)
          .pluck(:achievement, :unlocked_at).map { |achievement, unlocked_at| Unlock.new(achievement:, unlocked_at:) },
        card_backs: card_backs(player),
        friend_count: FriendsOf.call(player).size,
        invitations: Invitations.new(received: invitations.received.size, sent: invitations.sent.size),
        trades: trades(player, now),
        custom_sets: custom_sets(player),
        steam_library: steam_library(player),
        goals: goals(player),
        markers: markers(player),
        decks: decks(player),
        duels: duels(player),
        market: Market::ExportOf.call(player)
      )
    end

    def self.held_cards(player)
      Holding.where(player_id: player.id).where(Holding.arel_table[:quantity].gt(0)).order(:card_season_id)
        .pluck(:card_season_id, :quantity, :last_gained_at)
        .map { |id, quantity, last_gained_at| HeldCard.new(card_season_id: id, quantity:, last_gained_at:) }
    end

    def self.showcase(player)
      ShowcaseEntry.where(player_id: player.id).order(:position, :id).pluck(:card_season_id, :position)
        .map { |id, position| ShowcaseCard.new(card_season_id: id, position:) }
    end

    def self.packs(player)
      rows = Pack.where(player_id: player.id).order(:available_at, :id)
        .pluck(:token, :kind, :season_id, :card_back, :card_back_season, :available_at, :opened_at, :reveal_mode, :card_season_ids)
      numbers = Catalog::Season.where(id: rows.map { it[2] }.uniq).pluck(:id, :number).to_h
      rows.map do |token, kind, season_id, card_back, card_back_season, available_at, opened_at, reveal_mode, card_season_ids|
        unopened = opened_at.nil?
        PackRow.new(token:, kind:, season_number: numbers[season_id], available_at:, opened_at:, reveal_mode: unopened ? nil : reveal_mode,
          card_back: unopened ? nil : card_back || CardBacks::STANDARD, card_back_season: unopened ? nil : card_back_season,
          card_season_ids: unopened ? [] : card_season_ids)
      end
    end

    def self.set_tiers(player)
      tiers = SetTier.where(player_id: player.id).order(:reached_at, :set_id, :id).pluck(:set_id, :tier, :reached_by, :reached_at)
      sets = set_refs(tiers.map(&:first))
      tiers.filter_map do |set_id, tier, reached_by, reached_at|
        set = sets[set_id]
        ReachedTier.new(season_number: set.season_number, kind: set.kind, key: set.key, tier:, reached_by:, reached_at:) if set
      end
    end

    def self.card_backs(player)
      unlocks = CardBackUnlock.where(player_id: player.id).order(:unlocked_at, :back)
        .pluck(:back, :unlocked_at).map { |back, unlocked_at| BackUnlock.new(back:, unlocked_at:) }
      active, active_season = CardBacks.active_with_season(player)
      CardBackChoice.new(active:, active_season:, unlocks:)
    end

    def self.feed_entries(player)
      rows = FeedEntry.where(player_id: player.id).or(FeedEntry.where(partner_id: player.id)).order(:occurred_at, :id)
        .pluck(:kind, :player_id, :card_season_id, :partner_card_season_id, :occurred_at, :set_id, :tier, :set_count, :service, :grade)
      sets = set_refs(rows.filter_map { it[5] })
      rows.map do |kind, player_id, card_season_id, partner_card_season_id, occurred_at, set_id, tier, set_count, service, grade|
        if set_id
          Entry.new(kind:, card_season_id: nil, occurred_at:, set: sets[set_id], tier:, set_count:)
        else
          Entry.new(kind:, card_season_id: player_id == player.id ? card_season_id : partner_card_season_id, occurred_at:, service:, grade:)
        end
      end
    end

    def self.reactions(player)
      FeedReaction.where(player_id: player.id).joins(:feed_entry).order(:created_at, :id)
        .pluck(:kind, "game_feed_entries.token", "game_feed_entries.kind", :created_at)
        .map { |kind, entry_token, entry_kind, reacted_at| ReactionRow.new(kind:, entry_token:, entry_kind:, reacted_at:) }
    end

    def self.set_refs(set_ids)
      return {} if set_ids.empty?

      Catalog::Set.where(id: set_ids.uniq).joins(:season).pluck(:id, "catalog_seasons.number", :kind, :key)
        .to_h { |id, season_number, kind, key| [ id, SetRef.new(season_number:, kind:, key:) ] }
    end

    def self.trades(player, now)
      trades = Trade.where(proposer_id: player.id).or(Trade.where(recipient_id: player.id)).order(:proposed_at, :id).to_a
      items = TradeItem.where(trade_id: trades.map(&:id)).order(:card_season_id).group_by(&:trade_id)
      trades.map do |trade|
        side = trade.proposer_id == player.id ? "offer" : "request"
        offered = items.fetch(trade.id, []).select { it.side == side }
          .map { Line.new(card_season_id: it.card_season_id, quantity: it.quantity) }
        status = trade.open? && trade.expired?(now) ? "expired" : trade.status
        TradeRow.new(status:, proposed_at: trade.proposed_at, closed_at: trade.closed_at, offered:)
      end
    end

    def self.custom_sets(player)
      rows = CustomSet.custom.where(player_id: player.id).order(:id).pluck(:id, :token, :name, :kind, :created_at)
      games = CustomSetCardIds.call(rows.map(&:first))
      rows.map do |id, token, name, kind, created_at|
        CustomSetRow.new(token:, name:, kind:, created_at:, card_ids: games.fetch(id, []))
      end
    end

    def self.steam_library(player)
      id, token, created_at, synced_at, library_private_since = CustomSet.steam_library.where(player_id: player.id)
        .pick(:id, :token, :created_at, :synced_at, :library_private_since)
      return unless id

      LibraryRow.new(token:, created_at:, synced_at:, library_private_since:, card_ids: CustomSetCardIds.call([ id ]).fetch(id, []))
    end

    def self.goals(player)
      Goal.where(player_id: player.id).left_joins(:custom_set).order(:position)
        .pluck(:position, :set_kind, :set_key, Arel.sql("game_custom_sets.token"), :created_at)
        .map { |position, set_kind, set_key, custom_set_token, created_at| GoalRow.new(position:, set_kind:, set_key:, custom_set_token:, created_at:) }
    end

    def self.markers(player)
      state = PlayerState.find_by(player_id: player.id)
      Markers.new(profiles_viewed: ProfileVisit.where(viewer_id: player.id).count, profile_visits: ProfileVisit.where(visited_id: player.id).count, goals_completed: state&.goals_completed.to_i, source_code_opened_at: state&.source_code_opened_at, support_opened_at: state&.support_opened_at, code_contribution_at: state&.code_contribution_at, discord_member_at: state&.discord_member_at, supporter_at: state&.supporter_at)
    end

    def self.decks(player)
      rows = Deck.where(player_id: player.id).order(:id).pluck(:id, :name)
      cards = DeckCard.where(deck_id: rows.map(&:first)).order(:slot).pluck(:deck_id, :card_season_id).group_by(&:first)
      rows.map { |id, name| DeckRow.new(name:, card_season_ids: cards.fetch(id, []).map(&:last)) }
    end

    def self.duels(player)
      seats = DuelSeat.where(player_id: player.id).joins(:duel).where(game_duels: { state: "finished", practice: false }).includes(duel: :rounds)
        .order("game_duels.ended_at", :id)
      seats.map { |seat| duel_row(seat.duel, seat.role) }
    end

    def self.duel_row(duel, role)
      other = role == "challenger" ? "opponent" : "challenger"
      result = duel.result == "draw" ? "draw" : (duel.result == role ? "win" : "loss")
      rounds = duel.rounds.map { duel_round(it, role) }
      DuelRow.new(ended_at: duel.ended_at, score: duel[:"#{role}_score"], opponent_score: duel[:"#{other}_score"], result:, rounds:)
    end

    def self.duel_round(round, role)
      called = round.caller == role
      mine, theirs = called ? %w[caller answer] : %w[answer caller]
      outcome = round.winner.nil? ? "drawn" : (round.winner == role ? "won" : "lost")
      DuelRoundRow.new(number: round.number, called:, card_season_id: round[:"#{mine}_card_season_id"],
        opponent_card_season_id: round[:"#{theirs}_card_season_id"], stat: round.stat, direction: round.direction,
        value: round[:"#{mine}_value"], opponent_value: round[:"#{theirs}_value"], outcome:, automatic: round[:"#{mine}_automatic"],
        opponent_automatic: round[:"#{theirs}_automatic"])
    end

    private_class_method :duel_row, :duel_round, :markers, :held_cards, :showcase, :packs, :set_tiers, :card_backs, :feed_entries, :reactions, :set_refs, :trades, :custom_sets, :steam_library, :goals, :decks, :duels
  end
end
