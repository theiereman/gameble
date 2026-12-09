# What the board of a shooting duel shows one seat: the view the seat may see, the other player's name, and a token for
# the shot the page may send.
class DuelBoard
  Incoming = Data.define(:chance_percent, :seum_chance_percent, :damage, :riposte, :badges)
  Tally = Data.define(:shots, :hits, :accuracy_percent, :average_chance_percent, :damage_dealt, :riposte_dealt)
  DANGER_SHARE = 4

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

  def front(side) = side.hand.first(Game::DuelRules.shooting::FRONT_ROW)

  def shot_token = @shot_token ||= SecureRandom.base58(Game::DuelShot::TOKEN_LENGTH)

  def last_entry = journal.first

  def seconds_left = deadline && [ (deadline - Time.current).ceil, 0 ].max

  def targets = exposed?(theirs) ? [ nil ] : front(theirs)

  def clock_total = seconds_left && [ seconds_left, Game::DuelClock::SHOT.to_i ].max

  def in_danger? = !over? && mine.life.positive? && mine.life * DANGER_SHARE <= mine.max_life

  # What the middle of the board puts forward while nothing is aimed.
  def spotlight
    return :exposed if my_turn? && exposed?(theirs)
    return :danger if in_danger?

    last_entry&.hit && last_entry.damage.positive? ? :impact : :rest
  end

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

  # The figures the other side's last shot carried at its target, read from the lives before it.
  def incoming
    entry = last_entry
    return unless entry && !entry.pass && !entry.mine && entry.target

    damage = Game::DuelRules.shooting.hit_damage(entry.card, entry.target)
    riposte = Game::DuelRules.shooting.miss_riposte(entry.card, entry.target)
    mine_before = entry.mine_life + (entry.hit ? entry.damage : 0)
    theirs_before = entry.theirs_life + (entry.hit ? 0 : entry.riposte)
    badges = [ (:ko if damage.positive? && damage >= mine_before), (:riposte_ko if riposte.positive? && riposte >= theirs_before) ].compact
    Incoming.new(chance_percent: entry.chance_percent, seum_chance_percent: nil, damage:, riposte:, badges:)
  end

  private
    def percent_of(part, whole) = whole.zero? ? 0 : (100.0 * part / whole).round
end
