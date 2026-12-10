module Game
  class DuelClock
    CHALLENGE_STATES = %w[challenged accepted].freeze
    LAPSABLE = (CHALLENGE_STATES + %w[active]).freeze
    ACCEPT = 60.seconds
    DEFERRED_START = 48.hours
    DEFERRED_SHOT_DAYS = (1..3).freeze
    REMINDER = 2.hours
    SHOT = 30.seconds
    TURN = 45.seconds
    BOT_TURN = 1.second
    STAGING = 3.seconds
    TURN_STAGING = 11.seconds
    LEASE = 5.seconds
    HEARTBEAT = 2.seconds
    JOB_DELAY = 2.seconds
    ABSENCE = 60.seconds

    def initialize(duel, seats)
      @duel = duel
      @seats = seats
    end

    def open? = CHALLENGE_STATES.include?(@duel.state) || @duel.state == "active"

    def mover = challenge? ? :opponent : @duel.shooter.to_sym

    def challenge? = CHALLENGE_STATES.include?(@duel.state)

    def mover_seat = seat_of(mover)

    def live? = @duel.mode == "live"

    def deferred? = @duel.mode == "deferred"

    def present?(seat, now = Time.current) = live? && seat&.present_until.present? && seat.present_until >= now

    def away_until(role, now = Time.current)
      seat = seat_of(role.to_sym)
      absence_deadline(seat) if @duel.state == "active" && live? && seat && !present?(seat, now)
    end

    def deadline_on_return(seat, now)
      return [ @duel.move_deadline_at, now + SHOT ].max unless @duel.clock_restarted_move == @duel.move_number

      now + [ @duel.move_deadline_at - gone_by(seat), 0 ].max
    end

    def deadline(now = Time.current)
      at = @duel.move_deadline_at
      return at if at.nil? || @duel.state != "active" || !live? || present?(mover_seat, now)

      [ at, absence_deadline(mover_seat) ].max
    end

    def due?(now) = open? && deadline(now).present? && deadline(now) <= now

    def action(now)
      return unless due?(now)
      return :lapse if challenge? || (deferred? && @duel.shots.none?)
      return :forfeit if deferred?
      return unless live?

      present?(mover_seat, now) ? :pass : :forfeit
    end

    private

    def seat_of(role) = @seats.find { it.role == role.to_s }

    def gone_by(seat) = seat.present_until - LEASE + HEARTBEAT

    def absence_deadline(seat) = (seat.present_until || @duel.started_at || @duel.move_deadline_at) + ABSENCE
  end
end
