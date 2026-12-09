module Game
  module TradesOf
    RECENT = 14.days
    RECENT_LIMIT = 10

    Line = Data.define(:card_season_id, :quantity)

    OPEN_STATES = %i[yours theirs duel_received duel_sent in_duel].freeze

    Row = Data.define(:id, :token, :friend, :friend_title, :own_title, :state, :outcome, :friend_side, :own_side, :expires_at, :ended_at, :revision,
      :duel) do
      def open? = OPEN_STATES.include?(state)
      def waiting_on_you? = state == :yours || state == :duel_received || (state == :in_duel && duel&.your_turn)
      def duel_proposable? = state == :yours && duel.nil? && friend_side.any? && own_side.any?
      def card_season_ids = (friend_side + own_side).map(&:card_season_id).uniq
    end

    Result = Data.define(:yours, :theirs, :recent) do
      def empty? = yours.empty? && theirs.empty? && recent.empty?
      def first = yours.first || theirs.first || recent.first
    end

    def self.call(player, now: Time.current)
      return Result.new(yours: [], theirs: [], recent: []) unless player

      since = now - RECENT
      trades = of(player).where("closed_at IS NULL OR closed_at >= ?", since).to_a
      rows = rows(player, trades, now)
      recent = rows.reject(&:open?).select { |row| row.ended_at >= since }.sort_by { |row| [ -row.ended_at.to_f, -row.id ] }
      yours, theirs = rows.select(&:open?).sort_by { |row| [ row.expires_at, row.id ] }.partition(&:waiting_on_you?)
      Result.new(yours:, theirs:, recent: recent.first(RECENT_LIMIT))
    end

    def self.find(player, token, now: Time.current)
      return unless player && token.is_a?(String)

      rows(player, of(player).where(token:).to_a, now).first
    end

    def self.of(player)
      Trade.where(proposer_id: player.id).or(Trade.where(recipient_id: player.id))
    end
    private_class_method :of

    def self.rows(player, trades, now)
      return [] if trades.empty?

      items = TradeItem.where(trade_id: trades.map(&:id)).order(:card_season_id).group_by(&:trade_id)
      others = trades.map { |trade| other_id(trade, player) }.uniq
      friends = Accounts::PlayerDirectory.call.where(id: others, banned_at: nil).index_by(&:id)
      titles = ActiveProfileTitle.for_players([ player, *friends.values ])
      duels = TradeDuels.for(player, trades)

      trades.filter_map do |trade|
        friend = friends[other_id(trade, player)]
        next unless friend

        lines = items.fetch(trade.id, []).group_by(&:side).transform_values { |side| side.map { Line.new(card_season_id: it.card_season_id, quantity: it.quantity) } }
        offer = lines.fetch("offer", [])
        request = lines.fetch("request", [])
        proposer = trade.proposer_id == player.id
        duel = duels[trade.id]
        state, outcome, ended_at = state_of(trade, player, now, duel)
        Row.new(id: trade.id, token: trade.token, friend:, friend_title: titles[friend.id], own_title: titles[player.id], state:, outcome:,
          friend_side: proposer ? request : offer, own_side: proposer ? offer : request,
          expires_at: trade.expires_at, ended_at:, revision: trade.revision, duel:)
      end
    end
    private_class_method :rows

    def self.other_id(trade, player)
      trade.proposer_id == player.id ? trade.recipient_id : trade.proposer_id
    end
    private_class_method :other_id

    def self.state_of(trade, player, now, duel)
      if trade.open?
        return [ :closed, "expired", trade.expires_at ] if trade.expired?(now)
        return [ duel.by_you ? :duel_sent : :duel_received, nil, nil ] if duel&.proposed?

        [ trade.recipient_id == player.id ? :yours : :theirs, nil, nil ]
      elsif trade.status == "duelled"
        trade.closed_at ? [ :duelled, duel&.outcome == :won ? "won" : "lost", trade.closed_at ] : [ :in_duel, nil, nil ]
      elsif trade.status == "accepted"
        [ :concluded, "accepted", trade.closed_at ]
      else
        [ :closed, trade.status, trade.closed_at ]
      end
    end
    private_class_method :state_of
  end
end
