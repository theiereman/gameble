module Game
  module DeferredDuels
    OPEN = %w[challenged accepted active].freeze

    def self.for(player)
      return [] if player.nil?

      seats = DuelSeat.where(player_id: player.id, mode: "deferred", status: %w[seated invited]).select(:duel_id)
      Duel.includes(:seats).where(id: seats, state: OPEN).where("move_deadline_at > ?", Time.current).order(:move_deadline_at).to_a
    end

    def self.waiting_on(player) = self.for(player).select { waiting?(it, player) }

    def self.waiting_count(player) = waiting_on(player).size

    def self.waiting?(duel, player)
      role = duel.seat_of(player).role
      case duel.state
      when "challenged" then role == "opponent"
      when "accepted" then role == "challenger"
      else duel.shooter == role
      end
    end
  end
end
