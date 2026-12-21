module Game
  module Squads
    # The war whose window holds the time and whose opposing rosters seat both players, neither having left it; nil when there is none.
    module WarBetween
      def self.for(first, second, at: Time.current)
        return if first.nil? || second.nil? || first.id == second.id

        rows = seats_in_window(at).where(player_id: [ first.id, second.id ]).pluck("game_squad_war_sides.war_id", :side_id, :player_id)
        war_id, = rows.group_by(&:first).find { |_, seats| seats.map(&:last).uniq.size == 2 && seats.map(&:second).uniq.size == 2 }
        SquadWar.find(war_id) if war_id
      end

      def self.opponent_ids(player, at: Time.current)
        mine = seats_in_window(at).find_by(player_id: player.id)
        return [] unless mine

        SquadWarMember.where(left_at: nil).where(side_id: SquadWarSide.where(war_id: mine.side.war_id).where.not(id: mine.side_id).select(:id)).pluck(:player_id)
      end

      def self.seats_in_window(at)
        SquadWarMember.where(left_at: nil).joins(side: :war).where("game_squad_wars.starts_at <= :at AND game_squad_wars.ends_at > :at", at:)
      end
      private_class_method :seats_in_window
    end
  end
end
