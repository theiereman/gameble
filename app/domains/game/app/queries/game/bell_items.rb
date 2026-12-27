module Game
  module BellItems
    PER_KIND = 5

    TradeLine = Data.define(:token, :player, :revision)
    InvitationLine = Data.define(:token, :player)
    GoalLine = Data.define(:week_start, :reward_ready, :target, :reached)
    UpdateLine = Data.define(:token, :player, :outcome, :closed_at)
    ReactionLine = Data.define(:token, :name, :others, :count, :noticed_at, :kinds, :subject)
    ReactionSubject = Data.define(:card, :partner_card, :set)
    DuelLine = Data.define(:token, :opponent, :kind, :outcome, :score, :other_score, :ended_at, :noticed_at)
    PromotionLine = Data.define(:service, :grade, :player_token)
    SeatLossLine = Data.define(:season_number, :player_token)
    WarResult = Data.define(:won, :ours, :theirs, :by_share, :decided_by, :capsule)
    SquadLine = Data.define(:kind, :token, :squad_token, :squad_name, :inviter, :noticed_at, :result) do
      def initialize(result: nil, **rest) = super
    end
    MessageLine = Data.define(:trade_token, :player, :newest_token, :count)
    ReferralLine = Data.define(:count, :newcomer, :earned_at)
    Result = Data.define(:trades, :updates, :invitations, :reactions, :market, :orders, :wanted, :promotions, :seat_losses, :referrals, :daily, :goal, :duels, :squads, :messages)
    FINISHED_FOR = 7.days
    NOTICE_JOIN = "LEFT JOIN game_duel_notices ON game_duel_notices.duel_id = game_duel_seats.duel_id AND game_duel_notices.player_id = game_duel_seats.player_id"
    FINISHED_OR_NOTICED = <<~SQL.squish.freeze
      (game_duels.state = 'finished' AND game_duels.mode = 'live' AND game_duels.ended_at >= ?)
      OR (game_duel_notices.id IS NOT NULL AND (game_duel_notices.kind NOT IN ('finished', 'lapsed') OR game_duel_notices.noticed_at >= ?))
    SQL

    def self.call(player, now: Time.current, locale: I18n.locale)
      trades = trades_waiting(player, now).to_a
      updates = TradeUpdates.call(player, now:)
      invitations = invitations_waiting(player).to_a
      duels = duel_seats(player, now)
      unread = Conversations::UnreadMessages.call(player, limit: PER_KIND)
      referrals = Referral.waiting.where(referrer_id: player.id).order(:earned_at, :id).pluck(:referee_id, :earned_at)
      senders = Accounts::PlayerDirectory.call.where(id: trades.map(&:proposer_id) | invitations.map(&:sender_id) | updates.map(&:recipient_id) |
        unread.map(&:author_id) | referrals.map(&:first) | duels.filter_map { |seat| other_seat(seat).player_id }).index_by(&:id)

      Result.new(
        trades: trades.map { TradeLine.new(token: it.token, player: senders[it.proposer_id], revision: it.revision) },
        updates: updates.map { UpdateLine.new(token: it.token, player: senders[it.recipient_id], outcome: it.status, closed_at: it.closed_at) },
        invitations: invitations.map { InvitationLine.new(token: it.token, player: senders[it.sender_id]) },
        reactions: reaction_lines(ReactionUpdates.call(player, now:), locale),
        **MarketPort.bell_notices(player, locale:),
        promotions: promotions(player, now),
        seat_losses: seat_losses(player, now),
        referrals: referral_line(referrals, senders),
        daily: daily(player, now),
        goal: goal(player, now),
        duels: duels.map { duel_line(it, senders) },
        squads: SquadNotices.call(player, now:),
        messages: unread.filter_map { |row| MessageLine.new(trade_token: row.trade_token, player: senders[row.author_id], newest_token: row.newest_token, count: row.count) if senders[row.author_id] }
      )
    end

    def self.duel_seats(player, now)
      resuming = DuelInProgress.call(player)
      lines = DuelSeat.joins(:duel).joins(NOTICE_JOIN).includes(duel: :seats).select(:id, :duel_id, :role, :player_id, "game_duel_notices.kind AS notice_kind", "game_duel_notices.noticed_at")
        .where(player_id: player.id).where(FINISHED_OR_NOTICED, now - FINISHED_FOR, now - FINISHED_FOR).order(Arel.sql("COALESCE(game_duel_notices.noticed_at, game_duels.ended_at) DESC")).limit(PER_KIND)
      [ *resuming, *lines ]
    end
    private_class_method :duel_seats

    def self.other_seat(seat) = seat.duel.seats.find { it.role != seat.role }
    private_class_method :other_seat

    def self.duel_line(seat, senders)
      duel = seat.duel
      finished = duel.state == "finished"
      scores = duel.shooting? ? [ nil, nil ] : [ duel.challenger_score, duel.opponent_score ]
      scores = scores.reverse if seat.role == "opponent"
      outcome = { seat.role => :win, "draw" => :draw }.fetch(duel.result, :loss) if finished
      noticed = seat[:notice_kind]
      kind = noticed && noticed != "finished" ? noticed.to_sym : (finished ? :finished : :resume)
      DuelLine.new(token: duel.token, opponent: senders[other_seat(seat).player_id], kind:,
        outcome:, score: scores.first, other_score: scores.last, ended_at: duel.ended_at, noticed_at: seat[:noticed_at])
    end
    private_class_method :duel_line

    def self.trades_waiting(player, now)
      TradesWaiting.relation(player, now:)
        .order(:expires_at, :id)
        .limit(PER_KIND)
        .select(:id, :token, :proposer_id, :proposed_at)
    end
    private_class_method :trades_waiting

    def self.invitations_waiting(player)
      InvitationsWaiting.relation(player)
        .order(id: :desc)
        .limit(PER_KIND)
        .select(:id, :token, :sender_id)
    end
    private_class_method :invitations_waiting

    def self.reaction_lines(updates, locale)
      entries = updates.map(&:entry)
      cards = Catalog::CardViews.call(entries.flat_map { [ it.card_season_id, it.partner_card_season_id ] }.compact, locale:)
      sets = Catalog::SetsById.call(entries.filter_map(&:set_id))
      updates.map do |update|
        entry = update.entry
        subject = ReactionSubject.new(card: cards[entry.card_season_id]&.title, partner_card: cards[entry.partner_card_season_id]&.title,
          set: sets[entry.set_id])
        ReactionLine.new(token: entry.token, name: update.name, others: update.name ? update.reactors - 1 : 0, count: update.reactors,
          noticed_at: update.noticed_at, kinds: update.kinds, subject:)
      end
    end
    private_class_method :reaction_lines

    def self.promotions(player, now)
      PromotionNotice.where(player_id: player.id, created_at: (now - FINISHED_FOR)..).order(created_at: :desc, id: :desc).limit(PER_KIND)
        .pluck(:service, :grade).map { |service, grade| PromotionLine.new(service:, grade:, player_token: player.token) }
    end
    private_class_method :promotions

    def self.seat_losses(player, now)
      SeatNotice.where(player_id: player.id, created_at: (now - FINISHED_FOR)..).order(created_at: :desc, id: :desc).limit(PER_KIND)
        .pluck(:season_number).map { SeatLossLine.new(season_number: it, player_token: player.token) }
    end
    private_class_method :seat_losses

    def self.referral_line(waiting, players)
      return if waiting.empty?

      referee_id, earned_at = waiting.last
      newcomer = players[referee_id] if waiting.one?
      ReferralLine.new(count: waiting.size, newcomer: (newcomer unless newcomer&.banned?), earned_at:)
    end
    private_class_method :referral_line

    def self.daily(player, now)
      day = DailyBonusClaim.day_of(now)
      return if DailyBonusClaim.exists?(player_id: player.id, day:)

      day if Catalog::PublishedSeason.call.present?
    end
    private_class_method :daily

    def self.goal(player, now)
      reward = GoalRewardStatus.call(player, now:)
      if reward && !reward[:claimed]
        GoalLine.new(week_start: reward[:week_start], reward_ready: true, target: nil, reached: true)
      else
        week = CurrentGoal.call(now:)
        GoalLine.new(week_start: WeeklyGoal.week_start(now), reward_ready: false, target: week[:target], reached: week[:reached])
      end
    end
    private_class_method :goal
  end
end
