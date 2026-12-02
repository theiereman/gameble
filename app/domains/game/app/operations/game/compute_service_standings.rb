module Game
  class ComputeServiceStandings < ApplicationOperation
    def call(measures:)
      rows = Services::KEYS.flat_map do |service|
        figures = measures.map { it.figures.fetch(service) }
        measures.zip(figures, Services.percentiles(figures)).map { |measure, figure, percentile| { player_id: measure.player_id, service:, figure:, percentile: } }
      end

      transaction do
        ServiceStanding.where.not(player_id: measures.map(&:player_id)).delete_all
        ServiceStanding.upsert_all(rows, unique_by: [ :player_id, :service ]) unless rows.empty?
      end
      rows.size
    end
  end
end
