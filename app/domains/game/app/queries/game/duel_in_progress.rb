module Game
  module DuelInProgress
    def self.call(player)
      return if player.nil?

      seat = DuelSeat.includes(:duel).where(mode: "live").find_by(player_id: player.id, status: "seated")
      seat if seat&.duel&.state == "active"
    end

    def self.count(player) = call(player) ? 1 : 0

    def self.badge(player)
      return 0 if player.nil?

      DuelSeat.joins("JOIN game_duels ON game_duels.id = game_duel_seats.duel_id").where(player_id: player.id).where(BADGE_SQL, Time.current).count
    end

    BADGE_SQL = <<~SQL.squish.freeze
      (game_duel_seats.mode = 'live' AND game_duel_seats.status = 'seated' AND game_duels.state = 'active')
      OR (game_duel_seats.mode = 'deferred' AND game_duel_seats.status IN ('seated', 'invited') AND game_duels.move_deadline_at > ?
        AND game_duels.rules_version <> #{DuelRules.of_kind(:lanes)::VERSION}
        AND ((game_duels.state = 'challenged' AND game_duel_seats.role = 'opponent')
          OR (game_duels.state = 'accepted' AND game_duel_seats.role = 'challenger')
          OR (game_duels.state = 'active' AND game_duels.shooter = game_duel_seats.role)))
    SQL
  end
end
