module Game
  class DuelClock
    CHALLENGE_STATES = %w[challenged accepted].freeze
    LAPSABLE = (CHALLENGE_STATES + %w[active]).freeze
    ACCEPT = 60.seconds
    DEFERRED_START = 48.hours
    DEFERRED_TURN_DAYS = (1..3).freeze
    REMINDER = 2.hours
    TURN = 45.seconds
    BOT_TURN = 1.second
    TURN_STAGING = 11.seconds
    LEASE = 5.seconds
    HEARTBEAT = 2.seconds
    JOB_DELAY = 2.seconds
    ABSENCE = 60.seconds
    BOT_ROLE = :opponent

    def initialize(duel, seats)
      @duel = duel
      @seats = seats
    end

    def open? = CHALLENGE_STATES.include?(@duel.state) || @duel.state == "active"

    def challenge? = CHALLENGE_STATES.include?(@duel.state)

    def mover_seat = seat_of(:opponent)

    def live? = @duel.mode == "live"

    def deferred? = @duel.mode == "deferred"

    def present?(seat, now = Time.current) = live? && seat&.present_until.present? && seat.present_until >= now

    def away_until(role, now = Time.current)
      seat = seat_of(role.to_sym)
      absence_deadline(seat) if @duel.state == "active" && live? && seat && !present?(seat, now)
    end

    def deadline(now = Time.current) = lanes_turn? ? turn_deadline(now) : @duel.move_deadline_at

    def due?(now)
      return false unless open?
      return true if war_ended?(now)

      at = deadline(now)
      at.present? && at + (lanes_turn? ? JOB_DELAY : 0.seconds) <= now
    end

    def first_turn_deadline = [ @duel.move_deadline_at, @duel.started_at + @duel.turn_days.days ].max

    def action(now)
      return unless due?(now)
      return turn_action(now) if lanes_turn?
      :lapse if challenge?
    end

    def forfeiting_roles(now) = absent_seats(now).select { expiry(it) <= now }.map { it.role.to_sym }

    private

    def war_ended?(now) = challenge? && @duel.squad_war_id.present? && @duel.squad_war.ends_at <= now

    def lanes_turn? = @duel.state == "active" && @duel.lanes?

    def turn_deadline(now) = absent_seats(now).map { expiry(it) }.min || @duel.move_deadline_at

    def turn_action(now)
      return if @duel.practice?
      return unplayed? ? :lapse : :reveal if deferred?

      absent_seats(now).any? ? :forfeit : :reveal
    end

    def unplayed? = @duel.revealed_turns.zero? && @duel.placements.empty?

    def absent_seats(now)
      return [] unless live?

      @seats.reject { @duel.placed?(it.role) || present?(it, now) }
    end

    def expiry(seat) = [ @duel.move_deadline_at, absence_deadline(seat) ].max

    def seat_of(role) = @seats.find { it.role == role.to_s }

    def absence_deadline(seat) = (seat.present_until || @duel.started_at || @duel.move_deadline_at) + ABSENCE
  end
end
