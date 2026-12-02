module Game
  class DuelClock
    ACCEPT = 60.seconds
    SHOT = 8.seconds
    STAGING = 3.seconds
    LEASE = 5.seconds
    JOB_DELAY = 2.seconds
    ABSENCE = 60.seconds

    def initialize(duel, seats)
      @duel = duel
      @seats = seats
    end

    def open? = %w[challenged active].include?(@duel.state)

    def mover = @duel.state == "challenged" ? :opponent : @duel.shooter.to_sym

    def mover_seat = seat_of(mover)

    def live? = @duel.mode == "live"

    def present?(seat, now = Time.current) = live? && seat&.present_until.present? && seat.present_until >= now

    def away_until(role, now = Time.current)
      seat = seat_of(role.to_sym)
      absence_deadline(seat) if @duel.state == "active" && live? && seat && !present?(seat, now)
    end

    def deadline(now = Time.current)
      at = @duel.move_deadline_at
      return at if at.nil? || @duel.state != "active" || !live? || present?(mover_seat, now)

      [ at, absence_deadline(mover_seat) ].max
    end

    def due?(now) = open? && deadline(now).present? && deadline(now) <= now

    def action(now)
      return unless due?(now)
      return :lapse if @duel.state == "challenged"
      return unless live?

      present?(mover_seat, now) ? :pass : :forfeit
    end

    private

    def seat_of(role) = @seats.find { it.role == role.to_s }

    def absence_deadline(seat) = (seat.present_until || @duel.started_at || @duel.move_deadline_at) + ABSENCE
  end
end
