# What a finished lanes duel shows one seat under the header of its board.
class LanesResult
  TurnRow = Data.define(:row, :mine_score, :theirs_score)
  Pot = Data.define(:kind, :lines)
  PotLine = Data.define(:card, :quantity)
  Strike = Data.define(:turn, :lane, :points, :faces, :mine)
  DECIDING_SIDES = { win: [ true ], loss: [ false ], draw: [ true, false ] }.freeze
  LIVE_REMATCH_DEFERRED_DAYS = 1

  attr_reader :opponent

  delegate :outcome, :ending, :token, :practice, to: :view

  def initialize(duel, seat, view:, opponent:, journal:, locale:)
    @duel = duel
    @seat = seat
    @view = view
    @opponent = opponent
    @journal = journal
    @locale = locale
  end

  def score = view.mine.score

  def opponent_score = view.theirs.score

  def on_points? = ending == :points

  def by_absence? = ending == :absence && outcome != :draw

  def won? = outcome == :win

  def days_per_turn = (@duel.days_per_move if @duel.deferred?)

  def days_lasted = [ ((@duel.ended_at - @duel.started_at) / 1.day).ceil, 1 ].max

  def capsule = (@duel.capsule.to_sym if won? && @duel.capsule)

  def capsule_lost_to_removal? = won? && ending == :removed

  def widest_margin?
    return false unless won? && on_points? && !practice

    score - opponent_score == Game::DuelFeats.call(viewer).widest_margin
  end

  def head_to_head
    return @head_to_head if defined?(@head_to_head)

    record = opponent && Game::DuelRecord.against(viewer, [ opponent ]).fetch(opponent.id)
    @head_to_head = (record unless record == Game::DuelRecord::NONE)
  end

  def turns
    mine = theirs = 0
    @journal.reverse.map do |row|
      TurnRow.new(row:, mine_score: mine += row.mine_points, theirs_score: theirs += row.theirs_points)
    end
  end

  # The lane that struck the most points for each side that settled the result on points.
  def decisive_strikes = on_points? ? DECIDING_SIDES.fetch(outcome).filter_map { strongest_strike(mine: it) } : []

  def pot
    return @pot if defined?(@pot)

    stakes = Game::StakeLines.call(@duel)
    @pot = (pot_of(stakes) if stakes.values.any?(&:any?))
  end

  # :live challenges the friend at once, :busy waits for the viewer's other duel, :deferred opens the challenge sheet.
  def rematch
    return @rematch if defined?(@rematch)

    @rematch = (rematch_with_friend if friend)
  end

  def friend
    return @friend if defined?(@friend)

    @friend = opponent && !opponent.bot? ? sheet.friends.find { it.id == opponent.id } : nil
  end

  def rematch_days = @duel.deferred? ? @duel.days_per_move : LIVE_REMATCH_DEFERRED_DAYS

  private
    attr_reader :view

    def strongest_strike(mine:)
      dealt = mine ? :mine_dealt : :theirs_dealt
      turn, lane = view.turns.flat_map { |turn| turn.lanes.map { [ turn, it ] } }.max_by { |_, lane| lane.public_send(dealt) }
      return unless lane && lane.public_send(dealt).positive?

      faces = (mine ? lane.mine_cards : lane.theirs_cards).map(&:card)
      Strike.new(turn: turn.number, lane: LanesBoard::LANE_NAMES.fetch(lane.number - 1), points: lane.public_send(dealt), faces:, mine:)
    end

    def viewer = @viewer ||= Accounts::PlayerById.call(@seat.player_id)

    def sheet = @sheet ||= DuelChallengeSheet.new(viewer)

    def rematch_with_friend
      return :deferred if @duel.deferred? || !sheet.reachable?(friend)

      Game::DuelInProgress.call(viewer) ? :busy : :live
    end

    def pot_of(stakes)
      case outcome
      when :win then Pot.new(kind: :won, lines: pot_lines(stakes.except(@seat.role).values.flatten))
      when :loss then Pot.new(kind: :lost, lines: pot_lines(stakes.fetch(@seat.role)))
      else Pot.new(kind: :returned, lines: [])
      end
    end

    def pot_lines(lines)
      cards = Catalog::CardViews.call(lines.map(&:card_season_id), locale: @locale)
      lines.filter_map { |line| (card = cards[line.card_season_id]) && PotLine.new(card: card.with(card_id: nil), quantity: line.quantity) }
    end
end
