module Game
  module Squads
    # A player's place on the frozen roster of the war that is running: the rows that still hold it, and whether leaving now costs the war capsule.
    module WarSeat
      def self.rows_of(player, now: Time.current)
        SquadWarMember.where(player_id: player.id, left_at: nil)
          .where(side_id: SquadWarSide.joins(:war).where(game_squad_wars: { status: "running" }).where("game_squad_wars.starts_at <= :now AND game_squad_wars.ends_at > :now", now:).select(:id))
      end

      def self.holds?(player, now: Time.current) = player.present? && rows_of(player, now:).exists?
    end
  end
end
