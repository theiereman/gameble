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

    LANES_VERSION = DuelRules.of_kind(:lanes)::VERSION

    # The deferred half reads in SQL what DeferredDuels.awaited_roles reads from a duel.
    BADGE_SQL = <<~SQL.squish.freeze
      (game_duel_seats.mode = 'live' AND game_duel_seats.status = 'seated' AND game_duels.state = 'active')
      OR (game_duel_seats.status IN ('seated', 'invited') AND game_duels.move_deadline_at > ? AND (
        (game_duel_seats.mode IN ('live', 'deferred') AND game_duels.state = 'challenged' AND game_duel_seats.role = 'opponent')
        OR (game_duel_seats.mode = 'deferred' AND (
          (game_duels.state = 'accepted' AND game_duel_seats.role = 'challenger' AND game_duels.rules_version <> #{LANES_VERSION})
          OR (game_duels.state = 'active' AND game_duels.rules_version <> #{LANES_VERSION} AND game_duels.shooter = game_duel_seats.role)
          OR (game_duels.state = 'active' AND game_duels.rules_version = #{LANES_VERSION} AND NOT EXISTS (
            SELECT 1 FROM game_duel_placements WHERE game_duel_placements.duel_id = game_duels.id
              AND game_duel_placements.turn = game_duels.revealed_turns + 1 AND game_duel_placements.role = game_duel_seats.role))
        ))
      ))
    SQL
  end
end
