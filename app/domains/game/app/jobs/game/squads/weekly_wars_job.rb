module Game
  module Squads
    # Hourly and idempotent: the first run of a week from its Monday pairs the squads, a later run only catches up what
    # failed, and a week past its window or before the first war Monday is never paired.
    class WeeklyWarsJob < ActiveJob::Base
      LOCK_NAMESPACE = 0x57415253

      queue_as :default

      def perform(now: Time.current, first_war_monday: FIRST_WAR_MONDAY)
        starts_at = Squads.week_start(now)
        return if starts_at < first_war_monday || now >= starts_at + PAIRING_WINDOW

        holding_week_lock(starts_at) { pair(starts_at) }
      end

      private

      def pair(starts_at)
        StartRound.new.call(starts_at:).value!.each do |squad_a, squad_b|
          PairWar.new.call(squad_a:, squad_b:, starts_at:)
        rescue StandardError => error
          Rails.error.report(error, context: { squad_tokens: [ squad_a.token, squad_b.token ], starts_at: starts_at.iso8601 })
        end
      end

      def holding_week_lock(starts_at)
        ApplicationRecord.with_connection do |connection|
          key = starts_at.to_i / 1.week.to_i
          next unless connection.select_value(ApplicationRecord.sanitize_sql_array([ "SELECT pg_try_advisory_lock(?, ?)", LOCK_NAMESPACE, key ]))

          begin
            yield
          ensure
            connection.execute(ApplicationRecord.sanitize_sql_array([ "SELECT pg_advisory_unlock(?, ?)", LOCK_NAMESPACE, key ]))
          end
        end
      end
    end
  end
end
