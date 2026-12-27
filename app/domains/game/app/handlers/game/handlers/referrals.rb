module Game
  module Handlers
    # Returns the referrer who has just earned a capsule, or no one.
    module Referrals
      def self.call(event)
        [ Referral.reward_referrer_of(event.data.fetch(:player_id), event.metadata[:timestamp] || Time.current) ].compact
      end
    end
  end
end
