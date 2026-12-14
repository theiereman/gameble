module Game
  module Handlers
    module Referrals
      def self.call(event)
        Referral.reward_referrer_of(event.data.fetch(:player_id), event.metadata[:timestamp] || Time.current)
      end
    end
  end
end
