# What the page of a finished version-2 duel shows one seat: the row of the duel and the other player's name.
class ShootingResult
  def initialize(duel, seat)
    @duel = duel
    @seat = seat
  end

  def opponent
    return @opponent if defined?(@opponent)

    other = @duel.seats.find { it.role != @seat.role }
    @opponent = other&.player_id && Accounts::PlayerById.call(other.player_id)
  end

  def outcome
    case @duel.result
    when "draw" then :draw
    when @seat.role then :win
    else :loss
    end
  end

  def ending = @duel.ending.to_sym

  def practice = @duel.practice?

  def ended_at = @duel.ended_at

  def capsule = (@duel.capsule.to_sym if outcome == :win && @duel.capsule)

  def bot? = opponent&.bot?
end
