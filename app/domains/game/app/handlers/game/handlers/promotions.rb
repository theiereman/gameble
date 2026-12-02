module Game
  module Handlers
    module Promotions
      ANNOUNCED_GRADE = 3

      def self.call(event)
        return if event.data[:retroactive]

        player_id = event.data.fetch(:player_id)
        now = event.metadata[:timestamp] || Time.current
        event.data.fetch(:grades).each do |service, grade|
          if grade >= ANNOUNCED_GRADE
            FeedEntry.record_promotion(player_id:, service:, grade:, now:)
          else
            PromotionNotice.create!(player_id:, service:, grade:, created_at: now, updated_at: now)
          end
        end
      end
    end
  end
end
