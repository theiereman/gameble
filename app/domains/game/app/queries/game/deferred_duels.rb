module Game
  module DeferredDuels
    OPEN = %w[challenged accepted active].freeze

    def self.for(player)
      return [] if player.nil?

      seats = DuelSeat.where(player_id: player.id, mode: "deferred", status: %w[seated invited]).select(:duel_id)
      Duel.includes(:seats, :placements).where(id: seats, state: OPEN, rules_version: DuelRules.of_kind(:lanes)::VERSION)
        .where("move_deadline_at > ?", Time.current).order(:move_deadline_at).to_a
    end

    def self.waiting?(duel, player) = awaited_roles(duel).include?(duel.seat_of(player).role)

    def self.awaited_roles(duel)
      case duel.state
      when "challenged" then %w[opponent]
      else unplaced_roles(duel)
      end
    end

    def self.unplaced_roles(duel) = DuelRules.for(duel.rules_version)::ROLES.map(&:to_s).reject { duel.placed?(it) }
    private_class_method :unplaced_roles
  end
end
