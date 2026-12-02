class DuelChallenge
  Entry = Data.define(:view, :quantity, :price)

  attr_reader :view

  delegate :token, :move_number, :theirs, to: :view

  def self.received(player, locale:)
    duel = Game::PendingChallenge.received(player)
    new(duel, duel.seat_of(player), locale:) if duel
  end

  def initialize(duel, seat, locale:)
    @duel = duel
    @seat = seat
    @locale = locale
    @view = Game::DuelView.for(duel, seat, locale:)
  end

  def deferred? = @duel.deferred?

  def shot_days = @duel.shot_days

  def challenger? = @seat.role == "challenger"

  def staked? = lines.values.any?(&:any?)

  def double_or_nothing? = @duel.trade_id.present?

  def accepted? = @duel.state == "accepted"

  def mine_staked = entries(@seat.role)

  def theirs_staked = entries(challenger? ? "opponent" : "challenger")

  def seum = other && Game::SeumGauges.between(@seat.player_id, [ other.id ]).fetch(other.id)

  def other
    return @other if defined?(@other)

    seat = @duel.seats.find { it.role != @seat.role }
    @other = seat&.player_id && Accounts::PlayerById.call(seat.player_id)
  end

  private

  def lines = @lines ||= Game::StakeLines.call(@duel)

  def entries(side)
    ids = lines.values.flatten.map(&:card_season_id)
    @views ||= Catalog::CardViews.call(ids, locale: @locale)
    @prices ||= Game::Market::EditionPrices.call(ids)
    lines.fetch(side).filter_map { |line| (card = @views[line.card_season_id]) && Entry.new(card, line.quantity, @prices[line.card_season_id]) }
  end
end
