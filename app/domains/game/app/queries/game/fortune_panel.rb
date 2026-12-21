module Game
  module FortunePanel
    NEIGHBOURHOOD = 3

    Panel = Data.define(:standing, :rows)

    def self.call(viewer, now: Time.current)
      standing = FortuneStanding.call(viewer, period: :week, now:)
      Panel.new(standing:, rows: neighbourhood(viewer, standing, now))
    end

    def self.neighbourhood(viewer, standing, now)
      first = standing.rank ? (standing.rank - 1).clamp(1, [ standing.ranked_count - NEIGHBOURHOOD + 1, 1 ].max) : 1
      fortunes = FortuneBoard.ranked(now:).offset(first - 1).limit(NEIGHBOURHOOD).to_a
      return [] if fortunes.empty?

      FortuneBoard.rows(fortunes, ranked_count: standing.ranked_count, viewer:, now:)
    end

    private_class_method :neighbourhood
  end
end
