module Game
  module Squads
    # Hourly and idempotent: it first settles every war whose end and grace have passed; the first run of a week from its
    # Monday then pairs the squads, a later run only catches up what failed, and a week past its window or before the first
    # war Monday is never paired.
    class WeeklyWarsJob < ActiveJob::Base
      LOCK_NAMESPACE = 0x57415253

      queue_as :default

      def perform(now: Time.current, first_war_monday: FIRST_WAR_MONDAY)
        starts_at = Squads.week_start(now)

        holding_week_lock(starts_at) do
          settle(now)
          pair(starts_at) unless starts_at < first_war_monday || now >= starts_at + PAIRING_WINDOW
        end
      end

      private

      def settle(now)
        SquadWar.running.where(ends_at: ..(now - SETTLEMENT_GRACE)).order(:id).each do |war|
          SettleWar.new.call(war:, now:).value!
        rescue StandardError => error
          Rails.error.report(error, context: { war_token: war.token })
        end
      end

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
