module Game
  module OwnMetrics
    Mutation = Data.define(:service, :grade, :figure, :threshold) do
      def self.nearest(rows, focus, grade)
        thresholds = ServiceThreshold.where(grade:).pluck(:service, :value).to_h
        candidates = rows.reject { it.service == focus.service || (it.grade || 1) >= grade }
        nearest = candidates.each_with_index.max_by { |row, index| [ [ Rational(row.figure, thresholds.fetch(row.service)), 1 ].min, -index ] }&.first
        new(nearest.service, grade, nearest.figure, thresholds.fetch(nearest.service)) if nearest
      end
    end
  end
end
