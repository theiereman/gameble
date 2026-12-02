module Game
  class ComputeServiceThresholds < ApplicationOperation
    def call(measures:, now:)
      thresholds = Services.thresholds(Services::KEYS.to_h { |service| [ service, measures.map { it.figures.fetch(service) } ] })
      computed_on = DailyBonusClaim.day_of(now)

      transaction do
        ServiceThreshold.upsert_all(thresholds.flat_map { |service, values| values.map { |grade, value| { service:, grade:, value:, computed_on: } } },
          unique_by: [ :service, :grade ])
      end
      thresholds
    end
  end
end
