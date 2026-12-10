# What the board of a lanes duel shows one seat. It keeps the view to itself: the view holds both decks and the other
# side's hand, which never reach a page.
class LanesBoard
  MINUS = "−"
  SCORE_SEGMENTS = 30
  LANE_NAMES = %i[left centre right].freeze

  delegate :token, :turn, :turn_count, :budget, :most_cards_a_turn, :lane_places, :lanes, :stream_key, :move_number, :other_ready, to: :view

  def initialize(duel, seat, locale:)
    @duel = duel
    @seat = seat
    @view = Game::LanesSeatView.call(duel, seat, locale:)
  end

  def opponent
    return @opponent if defined?(@opponent)

    other = @duel.seats.find { it.role != @seat.role }
    @opponent = other&.player_id && Accounts::PlayerById.call(other.player_id)
  end

  def ready? = !view.committed.nil?

  def replays = LanesReplay.unseen(view)

  def accepting_cards? = !turn.nil? && !ready?

  def hand_places
    placed = committed.map { it.card.index }
    Array.new(view.hand_size) { view.mine.hand[it] }.map { |face| face unless placed.include?(face&.index) }
  end

  def committed_cards(lane) = committed.filter_map { it.card if it.lane == lane.number }

  def own_cards(lane) = lane.mine + committed_cards(lane)

  def pile_count = view.mine.pile_count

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

    def committed = view.committed.to_a
end
