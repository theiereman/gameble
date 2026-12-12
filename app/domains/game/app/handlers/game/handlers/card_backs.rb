module Game
  module Handlers
    module CardBacks
      EVENTS = {
        Game::SetTierReached => false,
        Game::SetCompleted => false,
        Game::SeasonAllocationReceived => true,
        Game::AchievementUnlocked => false,
        Game::AchievementClaimed => false
      }.freeze

      def self.call(event)
        retroactive = EVENTS.fetch(event.class) || event.data.fetch(:retroactive, false)
        GrantCardBacksJob.perform_later(event.data.fetch(:player_id), retroactive:)
      end

      def self.removed(aftermath)
        aftermath.tiers.map(&:player_id).uniq.each { GrantCardBacksJob.perform_later(it, retroactive: false) }
        aftermath.allocated_player_ids.each { GrantCardBacksJob.perform_later(it, retroactive: true) }
      end
    end
  end
end
