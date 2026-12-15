module Game
  module PublicMetrics
    def self.for(player, viewer, now: Time.current)
      star = ServiceStar.for(player, viewer)
      return unless star

      row = star.rows.find { it.service == star.post_service }
      return OwnMetrics::Post.none if star.suspended || row&.grade.nil?

      OwnMetrics::Post.for(player, row, now:, dormant: star.suspended)
    end
  end
end
