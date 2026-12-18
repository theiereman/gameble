module Game
  module Squads
    class SitOutSquads < ApplicationOperation
      def call(squads:, starts_at:, reason:)
        rows = squads.map { { squad_id: it.id, starts_at:, reason: reason.to_s, created_at: Time.current } }
        SquadSitOut.insert_all(rows, unique_by: %i[squad_id starts_at]) if rows.any?
      end
    end
  end
end
