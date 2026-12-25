module Game
  module Missions
    class CollectCapsule < Operation
      def initialize(random: SecureRandom)
        super()
        @random = random
      end

      def call(player:, mission:, period_start:)
        player = step require_player(player)

        transaction do
          step lock_bank(player)
          now = Time.current
          day = Day.at(now)
          mission = step running(day, mission, period_start)
          completion = step uncollected(player, mission, day)
          pool = step published_pool
          completion ||= recorded(player, mission, day, now)
          pack = Pack.create!(Pack.row(player_id: player.id, kind: :daily_mission, season_id: pool.season_id, available_at: now,
            card_season_ids: Draw.pack(odds: DrawOdds::DAILY_MISSION, size: Pack::DAILY_MISSION_SIZE, random: @random, pool:)))
          completion.update!(pack_id: pack.id)
          step publish(MissionCapsulesCollected.new(data: { player_id: player.id, pack_ids: [ pack.id ] }), stream_name: stream_name(player.id))
          pack
        end
      end

      private

      def running(day, key, period_start)
        mission = day.mission(key) if period_start == day.date
        mission ? Success(mission) : Failure(:mission_not_running)
      end

      def uncollected(player, mission, day)
        completion = completion_of(player, mission, day)
        return Failure(:mission_already_collected) if completion&.collected?

        completion || Progress.reached?(player, mission, day) ? Success(completion) : Failure(:mission_not_finished)
      end

      def recorded(player, mission, day, now)
        MissionCompletion.record(player_id: player.id, mission: mission.key, period_start: day.date, completed_at: now)
        completion_of(player, mission, day)
      end

      def completion_of(player, mission, day) = MissionCompletion.of_period(player.id, day.date).find_by(mission: mission.key)

      def published_pool
        pool = DrawPool.current
        pool ? Success(pool) : Failure(:mission_no_season)
      end
    end
  end
end
