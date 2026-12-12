# What the board of a lanes duel shows one seat. It keeps the view to itself: the view holds both decks and the other
# side's hand, which never reach a page.
class LanesBoard
  MINUS = "−"
  SCORE_SEGMENTS = 30
  LANE_NAMES = %i[left centre right].freeze

  JournalRow = Data.define(:number, :mine, :theirs, :mine_points, :theirs_points)

  delegate :token, :turn, :turn_count, :budget, :most_cards_a_turn, :lane_places, :lanes, :stream_key, :move_number, :other_ready, :practice, to: :view

  def initialize(duel, seat, locale:)
    @duel = duel
    @seat = seat
    @locale = locale
    @view = Game::LanesSeatView.call(duel, seat, locale:)
  end

  def opponent
    return @opponent if defined?(@opponent)

    other = @duel.seats.find { it.role != @seat.role }
    @opponent = other&.player_id && Accounts::PlayerById.call(other.player_id)
  end

  def ready? = !view.committed.nil?

  # A deferred duel plays out the last revealed turn only: the earlier ones stay in the journal.
  def replays = @replays ||= @duel.deferred? ? LanesReplay.unseen(view).last(1) : LanesReplay.unseen(view)

  def deferred? = view.state == :active && @duel.deferred?

  def deadline = view.deadline

  def days_and_hours_left = (seconds_until(view.deadline).to_i / 1.hour.to_f).ceil.divmod(24)

  def finished? = view.state == :finished

  def live? = view.state == :active && !view.practice && !@duel.deferred?

  def clock_seconds = (seconds_until(view.deadline) if live?)

  def clock_cap = Game::LanesSeatView::TURN_SECONDS

  def away_seconds = (seconds_until(view.away_until) if live?)

  def absence_seconds = Game::LanesSeatView::ABSENCE_SECONDS

  def empty_turn_warning? = view.empty_turn_warning

  def result
    @result ||= LanesResult.new(@duel, @seat, view:, opponent:, journal:, locale: @locale)
  end

  def accepting_cards? = !turn.nil? && !ready?

  def hand_places
    placed = committed.map { it.card.index }
    Array.new(view.hand_size) { view.mine.hand[it] }.map { |face| face unless placed.include?(face&.index) }
  end

  def committed_cards(lane) = committed.filter_map { it.card if it.lane == lane.number }

  def own_cards(lane) = lane.mine + committed_cards(lane)

  def pile_count = view.mine.pile_count

  def pile = view.mine.pile

  def opponent_hand = view.theirs.hand

  def journal
    view.turns.map do |turn|
      JournalRow.new(number: turn.number, mine: placed_faces(turn.mine), theirs: placed_faces(turn.theirs),
        mine_points: turn.lanes.sum(&:mine_dealt), theirs_points: turn.lanes.sum(&:theirs_dealt))
    end
  end

  # Every card the seat may open, keyed by the side and the card's place in that side's deck.
  def detail_cards
    mine = lanes.flat_map { own_cards(it) }.to_h { [ card_key(:mine, it), it ] }
    theirs = (lanes.flat_map(&:theirs) + opponent_hand).to_h { [ card_key(:theirs, it), it ] }
    mine.merge(theirs)
  end

  def card_key(side, face) = "#{side}:#{face.index}"

  def score = view.mine.score

  def opponent_score = view.theirs.score

  def spent = committed.sum { it.card.cost }

  def lead = score - opponent_score

  def lead_segments = (score - opponent_score).clamp(0, SCORE_SEGMENTS)

  def trail_segments = (opponent_score - score).clamp(0, SCORE_SEGMENTS)

  def lane_name(lane) = LANE_NAMES.fetch(lane.number - 1)

  def signed(amount)
    return "0" if amount.zero?

    amount.positive? ? "+#{amount}" : "#{MINUS}#{amount.abs}"
  end

  def standing(lane) = standing_of(lane.figure)

  def standing_of(figure)
    return :even if figure.zero?

    figure.positive? ? :ahead : :behind
  end

  private
    attr_reader :view

    def seconds_until(time) = time && [ (time - Time.current).ceil, 0 ].max

    def placed_faces(placed) = placed.to_a.map(&:card)

    def committed = view.committed.to_a
end
