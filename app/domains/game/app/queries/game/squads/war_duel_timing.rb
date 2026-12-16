module Game
  module Squads
    # Whether a war duel challenged at a given time could still be running when the war ends, from the move deadlines of the duel clock.
    module WarDuelTiming
      def self.too_late?(war, live:, days:, challenged_at:, now: Time.current)
        war.present? && latest_end(live:, days:, challenged_at:, now:) > war.ends_at
      end

      def self.latest_end(live:, days:, challenged_at:, now:)
        turns = LanesRules.turns
        return challenged_at + DuelClock::ACCEPT + turns * (DuelClock::TURN + DuelClock::TURN_STAGING) if live

        [ challenged_at + DuelClock::DEFERRED_START, now + days.days ].max + (turns - 1) * days.days
      end
      private_class_method :latest_end
    end
  end
end
