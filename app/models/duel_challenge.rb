class DuelChallenge
  attr_reader :view

  delegate :token, :move_number, :theirs, to: :view

  def self.received(player, locale:)
    duel = Game::PendingChallenge.received(player)
    new(duel, duel.seat_of(player), locale:) if duel
  end

  def initialize(duel, seat, locale:)
    @duel = duel
    @seat = seat
    @view = Game::DuelView.for(duel, seat, locale:)
  end

  def challenger? = @seat.role == "challenger"

  def other
    return @other if defined?(@other)

    seat = @duel.seats.find { it.role != @seat.role }
    @other = seat&.player_id && Accounts::PlayerById.call(seat.player_id)
  end
end
