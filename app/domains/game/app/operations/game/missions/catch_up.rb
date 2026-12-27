module Game
  module Missions
    class CatchUp < Operation
      def call(player:, now: Time.current)
        player = step require_player(player)
        rows = unrecorded(player, Periods.at(now).map(&:previous), now)
        return 0 if rows.empty?

        transaction do
          step lock_bank(player)
          MissionCompletion.record_all(rows)
        end
      end

      private

      def unrecorded(player, periods, now)
        rows = Finished.rows(player, periods, at: now)
        recorded = MissionCompletion.of_period(player.id, periods.map(&:date)).pluck(:mission)
        rows.reject { recorded.include?(it[:mission]) }
      end
    end
  end
end
