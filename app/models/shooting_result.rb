# What the result of a finished version-2 duel shows one seat: its shots and lives, and the other player's name.
class ShootingResult
  Tally = Data.define(:shots, :hits, :accuracy_percent, :average_chance_percent, :damage_dealt, :riposte_dealt)

  attr_reader :view

  delegate :mine, :theirs, :journal, :practice, :outcome, :ending, to: :view

  def initialize(duel, seat, locale:)
    @duel = duel
    @seat = seat
    @view = Game::ShootingSeatView.call(duel, seat, locale:)
  end

  def opponent
    return @opponent if defined?(@opponent)

    other = @duel.seats.find { it.role != @seat.role }
    @opponent = other&.player_id && Accounts::PlayerById.call(other.player_id)
  end

  def capsule = (@duel.capsule.to_sym if outcome == :win && @duel.capsule)

  def bot? = opponent&.bot?

  def shots = journal.reject(&:pass).reverse

  def best_shot = shots.select { it.mine && it.hit }.min_by(&:chance_percent)

  def life_chart = @life_chart ||= DuelLifeChart.new(shots, mine: mine.max_life, theirs: theirs.max_life)

  # A side deals damage with its hits and with the ripostes of the other side's misses.
  def tally(mine:)
    own, other = shots.partition { it.mine == mine }
    hits = own.select(&:hit)
    riposte = other.reject(&:hit).sum(&:riposte)
    Tally.new(shots: own.size, hits: hits.size, accuracy_percent: percent_of(hits.size, own.size),
      average_chance_percent: percent_of(own.sum(&:chance_percent), own.size * 100), damage_dealt: hits.sum(&:damage) + riposte, riposte_dealt: riposte)
  end

  private
    def percent_of(part, whole) = whole.zero? ? 0 : (100.0 * part / whole).round
end
