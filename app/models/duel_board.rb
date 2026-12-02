# What the board of a shooting duel shows one seat: the view the seat may see, the other player's name, and a token for
# the shot the page may send.
class DuelBoard
  attr_reader :view

  delegate :mine, :theirs, :options, :journal, :token, :practice, :move_number, :outcome, :ending, :my_turn?, :over?, :deadline, :away_until, :seum_ready, to: :view

  def initialize(duel, seat, locale:)
    @duel = duel
    @seat = seat
    @view = Game::DuelView.for(duel, seat, locale:)
  end

  def opponent
    return @opponent if defined?(@opponent)

    other = @duel.seats.find { it.role != @seat.role }
    @opponent = other&.player_id && Accounts::PlayerById.call(other.player_id)
  end

  def deferred? = @duel.deferred?

  def due_at = @duel.move_deadline_at

  def unseen = @unseen ||= deferred? ? journal.reverse.select { !it.mine && it.number > @seat.seen_move_number } : []

  def capsule = (@duel.capsule.to_sym if outcome == :win && @duel.capsule)

  def bot? = opponent&.bot?

  def exposed?(side) = side.hand.empty?

  def front(side) = side.hand.first(Game::DuelRules::V2::FRONT_ROW)

  def shot_token = @shot_token ||= SecureRandom.base58(Game::DuelShot::TOKEN_LENGTH)

  def last_entry = journal.first

  def seconds_left = deadline && [ (deadline - Time.current).ceil, 0 ].max

  def option_for(card, target) = options.find { it.card == card.index && it.target == target&.index }

  def targets = exposed?(theirs) ? [ nil ] : front(theirs)

  def options_by_pair = options.index_by { [ it.card, it.target ] }
end
