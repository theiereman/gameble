module Game
  module FortuneDistribution
    BANDS = 49
    CACHE_LIFETIME = 5.minutes

    BAND_SQL = "ROUND((#{FortuneScale::LIMIT} * TANH(game_fortunes.z_score / 2) + #{FortuneScale::LIMIT}) * #{BANDS - 1} / #{2 * FortuneScale::LIMIT})::integer".freeze

    Result = Data.define(:counts) do
      def total = counts.sum

      def peak = counts.max

      def crowded_index = FortuneDistribution.index_of(counts.index(peak))
    end

    def self.call(period = :week, now: Time.current)
      key = [ "game/fortune_distribution", period, WeeklyGoal.week_start(now).iso8601 ]
      Result.new(counts: Rails.cache.fetch(key, expires_in: CACHE_LIFETIME) { read(period, now) })
    end

    def self.band_of(index) = ((index + FortuneScale::LIMIT) * (BANDS - 1) / (2.0 * FortuneScale::LIMIT)).round

    def self.index_of(band) = ((band * 2.0 * FortuneScale::LIMIT / (BANDS - 1)) - FortuneScale::LIMIT).round

    def self.read(period, now)
      by_band = Fortune.of_period(period, now).listed.group(Arel.sql(BAND_SQL)).count
      Array.new(BANDS) { |band| by_band.fetch(band, 0) }
    end

    private_class_method :read
  end
end
