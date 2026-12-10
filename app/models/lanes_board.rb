# What the board of a lanes duel shows one seat. It keeps the view to itself: the view holds both decks and the other
# side's hand, which never reach a page.
class LanesBoard
  MINUS = "−"
  SCORE_SEGMENTS = 30
  LANE_NAMES = %i[left centre right].freeze

  delegate :turn, :turn_count, :budget, :lanes, to: :view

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

  def hand = view.mine.hand

  def hand_places = Array.new(view.hand_size) { hand[it] }

  def pile_count = view.mine.pile_count

  def score = view.mine.score

  def opponent_score = view.theirs.score

  def spent = 0

  def lead_segments = (score - opponent_score).clamp(0, SCORE_SEGMENTS)

  def trail_segments = (opponent_score - score).clamp(0, SCORE_SEGMENTS)

  def lane_name(lane) = LANE_NAMES.fetch(lane.number - 1)

  def signed(amount)
    return "0" if amount.zero?

    amount.positive? ? "+#{amount}" : "#{MINUS}#{amount.abs}"
  end

  def standing(lane)
    return :even if lane.figure.zero?

    lane.figure.positive? ? :ahead : :behind
  end

  private
    attr_reader :view
end
