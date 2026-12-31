class DuelChallenge
  attr_reader :view

  delegate :token, :move_number, :theirs, to: :view

  def self.received(player, locale:)
    duel = Game::PendingChallenge.received(player)
    new(duel, duel.seat_of(player), locale:) if duel
  end

  def self.sent(player, token, locale:)
    duel = token.is_a?(String) ? Game::DuelByToken.call(token) : Game::PendingChallenge.sent(player)
    seat = duel&.seat_of(player)
    new(duel, seat, locale:) if seat&.role == "challenger" && duel.trade_id.nil?
  end

  def initialize(duel, seat, locale:)
    @duel = duel
    @seat = seat
    @locale = locale
    @view = Game::ChallengeSeatView.call(duel, seat, locale:)
  end

  def deferred? = @duel.deferred?

  def shown_defence(face) = @duel.arena? ? face.defence : Game::LanesRules.play_defence(face.defence)

  def days_per_move = @duel.turn_days

  def challenger? = @seat.role == "challenger"

  def deck_token = @seat.deck_token

  def deck_sheet
    player = Accounts::PlayerById.call(@seat.player_id)
    DuelChallengeSheet.new(player, decks: DuelDecks.for(player, locale: @locale))
  end

  def too_late? = Game::Squads::WarDuelTiming.too_late?(@duel.squad_war, live: !deferred?, days: days_per_move, challenged_at: @duel.created_at)

  def pending? = @duel.state == "challenged"

  def started? = @duel.started?

  def lapsed? = @duel.state == "lapsed"

  def seconds_left(now = Time.current) = [ (@duel.move_deadline_at - now).ceil, 0 ].max

  def other
    return @other if defined?(@other)

    seat = @duel.seats.find { it.role != @seat.role }
    @other = seat&.player_id && Accounts::PlayerById.call(seat.player_id)
  end
end
