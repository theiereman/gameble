module Game
  module ExportOf
    SlotRow = Data.define(:kind, :bought)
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
    TradeRow = Data.define(:status, :proposed_at, :closed_at, :last_opened_at, :offered)
    Invitations = Data.define(:received, :sent)
    SquadRow = Data.define(:name, :role, :joined_at, :visibility, :crest)
    SquadInvitationRow = Data.define(:direction, :squad_name, :status, :sent_at, :expires_at)
    CustomSetRow = Data.define(:token, :name, :kind, :created_at, :shared_at, :card_ids)
    FollowedSetRow = Data.define(:token, :name, :followed_at)
    LibraryRow = Data.define(:token, :created_at, :synced_at, :library_private_since, :card_ids)
    GoalRow = Data.define(:position, :set_kind, :set_key, :custom_set_token, :created_at)
    DeckRow = Data.define(:name, :card_season_ids)
    DuelRoundRow = Data.define(:number, :called, :card_season_id, :opponent_card_season_id, :stat, :direction, :value, :opponent_value,
      :outcome, :automatic, :opponent_automatic)
    DuelStakeRow = Data.define(:by_you, :card_season_id, :quantity)
    # A season duel names the game (`card_id`), the lanes duel an edition of it (`card_season_id`).
    DuelPlacementRow = Data.define(:lane, :card_season_id, :card_id) do
      def initialize(lane:, card_season_id: nil, card_id: nil) = super
    end
    # `yours` and `theirs` are nil for a seat that placed nothing before the turn closed.
    DuelTurnRow = Data.define(:number, :yours, :theirs) do
      def placements = yours.to_a + theirs.to_a

      def card_season_ids = placements.filter_map(&:card_season_id)

      def card_ids = placements.filter_map(&:card_id)
    end
    DuelRow = Data.define(:ended_at, :score, :opponent_score, :result, :rounds, :rules_version, :mode, :ending, :turns, :stakes) do
      def card_season_ids
        rounds.flat_map { [ it.card_season_id, it.opponent_card_season_id ] } + turns.flat_map(&:card_season_ids) + stakes.map(&:card_season_id)
      end
    end
    OngoingDuel = Data.define(:view, :cards, :stakes) do
      def card_season_ids = cards.values + stakes.map(&:card_season_id)
    end

    MessageRow = Data.define(:trade_token, :body, :sent_at)

    SquadWarRow = Data.define(:starts_at, :ends_at, :squad_name, :left_at, :outcome, :capsule_token)

    MissionRow = Data.define(:mission, :period_start, :weekly, :completed_at, :capsule_token)

    DailyPixelPlayRow = Data.define(:puzzle_date, :attempts, :found_at, :finished_at, :capsule_granted)

    Markers = Data.define(:profiles_viewed, :profile_visits, :goals_completed, :source_code_opened_at, :support_opened_at, :code_contribution_at, :discord_member_at, :supporter_at)

    Result = Data.define(:friend_code, :held_cards, :showcase, :packs, :daily_bonus_days, :goal_reward_weeks, :contributions,
      :set_tiers, :discoveries, :feed_entries, :reactions, :unlocks, :card_backs, :menu_theme, :friend_count, :invitations, :squad, :squad_invitations, :trades, :custom_sets, :followed_sets, :steam_library, :goals, :markers, :decks, :duels, :ongoing_duels, :market, :bought_slots, :services, :daily_pixel_plays, :squad_wars, :messages, :missions, :season) do
      def season_card_ids = season.card_ids + duels.flat_map(&:turns).flat_map(&:card_ids)

      def card_season_ids
        (held_cards.map(&:card_season_id) + showcase.map(&:card_season_id) + packs.flat_map(&:card_season_ids) + discoveries.map(&:card_season_id) +
          feed_entries.filter_map(&:card_season_id) + trades.flat_map { |trade| trade.offered.map(&:card_season_id) } + decks.flat_map(&:card_season_ids) + duels.flat_map(&:card_season_ids) + ongoing_duels.flat_map(&:card_season_ids) +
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
        menu_theme: MenuThemes.active(player),
        friend_count: FriendsOf.call(player).size,
        invitations: Invitations.new(received: invitations.received.size, sent: invitations.sent.size),
        squad: squad(player),
        squad_invitations: squad_invitations(player),
        trades: trades(player, now),
        custom_sets: custom_sets(player),
        followed_sets: followed_sets(player),
        steam_library: steam_library(player),
        goals: goals(player),
        markers: markers(player),
        decks: decks(player),
        duels: duels(player),
        ongoing_duels: ongoing_duels(player),
        market: MarketPort.export_of(player),
        bought_slots: bought_slots(player),
        services: ServiceExportOf.call(player),
        daily_pixel_plays: daily_pixel_plays(player),
        squad_wars: squad_wars(player),
        messages: messages(player),
        missions: missions(player),
        season: SeasonExportOf.call(player)
      )
    end

    def self.daily_pixel_plays(player)
      PixelPlay.where(player_id: player.id).where.not(finished_at: nil).joins(:puzzle).order("game_daily_pixels.puzzle_date")
        .pluck("game_daily_pixels.puzzle_date", Arel.sql("cardinality(game_daily_pixel_plays.card_season_ids)"), :found_at, :finished_at, :capsule_odds)
        .map { |date, attempts, found_at, finished_at, odds| DailyPixelPlayRow.new(puzzle_date: date, attempts:, found_at:, finished_at:, capsule_granted: odds.present?) }
    end

    def self.missions(player)
      rows = MissionCompletion.where(player_id: player.id).order(:period_start, :completed_at, :id).pluck(:mission, :period_start, :completed_at, :pack_id)
      tokens = Pack.where(id: rows.filter_map(&:last)).pluck(:id, :token).to_h
      weekly = Missions::Calendar.weekly_list.map(&:key)
      rows.map do |mission, period_start, completed_at, pack_id|
        MissionRow.new(mission:, period_start:, weekly: weekly.include?(mission), completed_at:, capsule_token: tokens[pack_id])
      end
    end

    def self.messages(player)
      rows = Message.where(author_id: player.id).joins(:conversation).order(:id).pluck("game_conversations.trade_id", :body, :created_at)
      tokens = Trade.where(id: rows.map(&:first)).pluck(:id, :token).to_h
      rows.map { |trade_id, body, sent_at| MessageRow.new(trade_token: tokens[trade_id], body:, sent_at:) }
    end

    def self.squad_wars(player)
      rows = SquadWarMember.where(player_id: player.id).includes(side: [ :squad, :war ]).order(:starts_at, :id).to_a
      tokens = Pack.where(id: rows.filter_map(&:capsule_pack_id)).pluck(:id, :token).to_h
      rows.map do |row|
        war = row.side.war
        outcome = war.settled? ? (row.side.won? ? "won" : "lost") : "running"
        SquadWarRow.new(starts_at: war.starts_at, ends_at: war.ends_at, squad_name: Squads::DisplayName.for(row.side.squad, player),
          left_at: row.left_at, outcome:, capsule_token: tokens[row.capsule_pack_id])
      end
    end

    def self.squad(player)
      squad = SquadMembership.squad_of(player)
      return unless squad

      joined_at = SquadMember.where(squad_id: squad.id, player_id: player.id).pick(:joined_at)
      crest = squad.slice(*Squads::Crest.columns.keys).symbolize_keys
      SquadRow.new(name: Squads::DisplayName.for(squad, player), role: squad.leader_id == player.id ? "leader" : "member", joined_at:,
        visibility: squad.visibility, crest:)
    end

    def self.squad_invitations(player)
      SquadInvitation.where(inviter_id: player.id).or(SquadInvitation.where(invitee_id: player.id)).includes(:squad).order(:created_at, :id).map do |invitation|
        SquadInvitationRow.new(direction: invitation.inviter_id == player.id ? "sent" : "received", squad_name: Squads::DisplayName.for(invitation.squad, player),
          status: invitation.status, sent_at: invitation.created_at, expires_at: invitation.expires_at)
      end
    end

    def self.bought_slots(player) = CapacitySlot.where(player_id: player.id).order(:kind).pluck(:kind, :bought).map { SlotRow.new(*it) }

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
      numbers = Catalog::SeasonFacts.call.where(id: rows.map { it[2] }.uniq).pluck(:id, :number).to_h
      rows.map do |token, kind, season_id, card_back, card_back_season, available_at, opened_at, reveal_mode, card_season_ids|
        unopened = opened_at.nil?
        PackRow.new(token:, kind:, season_number: numbers[season_id], available_at:, opened_at:, reveal_mode: unopened ? nil : reveal_mode,
          card_back: unopened ? nil : card_back || CardBackCatalog::STANDARD, card_back_season: unopened ? nil : card_back_season,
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
      active, active_season = CardBackCatalog.active_with_season(player)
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

      Catalog::SetFacts.call.with_season_number.where(id: set_ids.uniq)
        .to_h { |set| [ set.id, SetRef.new(season_number: set.season_number, kind: set.kind, key: set.key) ] }
    end

    def self.trades(player, now)
      trades = Trade.involving(player).order(:proposed_at, :id).to_a
      items = TradeItem.where(trade_id: trades.map(&:id)).order(:card_season_id).group_by(&:trade_id)
      opened_at = TradeView.where(player_id: player.id).pluck(:trade_id, :seen_at).to_h
      trades.map do |trade|
        side = trade.proposer_id == player.id ? "offer" : "request"
        offered = items.fetch(trade.id, []).select { it.side == side }
          .map { Line.new(card_season_id: it.card_season_id, quantity: it.quantity) }
        status = trade.open? && trade.expired?(now) ? "expired" : trade.status
        TradeRow.new(status:, proposed_at: trade.proposed_at, closed_at: trade.closed_at, last_opened_at: opened_at[trade.id], offered:)
      end
    end

    def self.custom_sets(player)
      rows = CustomSet.custom.where(player_id: player.id).order(:id).pluck(:id, :token, :name, :kind, :created_at, :shared_at)
      games = CustomSetCardIds.call(rows.map(&:first))
      rows.map do |id, token, name, kind, created_at, shared_at|
        CustomSetRow.new(token:, name:, kind:, created_at:, shared_at:, card_ids: games.fetch(id, []))
      end
    end

    def self.followed_sets(player)
      FollowedCustomSets.of(player).joins(:follows).where(game_custom_set_follows: { player_id: player.id }).order("game_custom_set_follows.id")
        .pluck(:token, :name, "game_custom_set_follows.created_at").map { FollowedSetRow.new(*it) }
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
      seats = DuelSeat.where(player_id: player.id).joins(:duel).where(game_duels: { state: "finished" }).where.not(game_duels: { mode: "practice" })
        .includes(duel: [ :rounds, :placements, :stakes ]).order("game_duels.ended_at", :id)
      seats.map { |seat| duel_row(seat.duel, seat.role) }
    end

    def self.ongoing_duels(player)
      seats = DuelSeat.where(player_id: player.id).joins(:duel).where(game_duels: { state: "active", rules_version: DuelRules.of_kind(:lanes)::VERSION })
        .where.not(game_duels: { mode: "practice" }).includes(duel: [ :seats, :placements, :stakes ]).order("game_duels.started_at", :id)
      seats.map { ongoing_duel(it) }
    end

    def self.ongoing_duel(seat)
      duel = seat.duel
      view = LanesDuelView.for(duel, seat)
      placed = view.turns.flat_map { |turn| turn.mine.to_a.map { [ :mine, it.card ] } + turn.theirs.to_a.map { [ :theirs, it.card ] } }
      faces = view.mine.hand.map { [ :mine, it ] } + view.theirs.hand.map { [ :theirs, it ] } + view.committed.to_a.map { [ :mine, it.card ] } + placed
      OngoingDuel.new(view:, cards: snapshot_ids(duel, seat.role, faces), stakes: stakes(duel, seat.role))
    end

    def self.snapshot_ids(duel, role, faces)
      foe = DuelRules.other(role).to_s
      faces.to_h { |side, face| [ [ side, face.index ], duel.snapshot(side == :mine ? role : foe).fetch(face.index)[:card_season_id] ] }
    end

    def self.stakes(duel, role)
      duel.stakes.sort_by(&:id).map { DuelStakeRow.new(by_you: it.side == role, card_season_id: it.card_season_id, quantity: it.quantity) }
    end

    def self.duel_row(duel, role)
      other = role == "challenger" ? "opponent" : "challenger"
      result = duel.result == "draw" ? "draw" : (duel.result == role ? "win" : "loss")
      rounds = duel.rounds.map { duel_round(it, role) }
      DuelRow.new(ended_at: duel.ended_at, score: duel[:"#{role}_score"], opponent_score: duel[:"#{other}_score"], result:, rounds:,
        rules_version: duel.rules_version, mode: duel.mode, ending: duel.ending, turns: duel_turns(duel, role), stakes: stakes(duel, role))
    end

    def self.duel_turns(duel, role)
      return [] unless duel.lanes? || duel.arena?

      foe = DuelRules.other(role).to_s
      by_turn = duel.placements.group_by(&:turn)
      (1..duel.revealed_turns).map do |number|
        rows = by_turn.fetch(number, []).group_by(&:role)
        DuelTurnRow.new(number:, yours: placements_of(duel, role, rows[role]), theirs: placements_of(duel, foe, rows[foe]))
      end
    end

    def self.placements_of(duel, role, rows)
      rows&.reject(&:no_card?)&.map { DuelPlacementRow.new(lane: it.lane, **duel.snapshot(role).fetch(it.card_index).slice(:card_season_id, :card_id)) }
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

    private_class_method :duel_row, :duel_round, :markers, :held_cards, :bought_slots, :showcase, :packs, :set_tiers, :card_backs, :feed_entries, :reactions, :squad, :squad_wars, :messages, :missions, :squad_invitations, :set_refs, :trades, :custom_sets, :followed_sets, :steam_library, :goals, :decks, :duels, :ongoing_duels, :ongoing_duel, :snapshot_ids, :placements_of
  end
end
