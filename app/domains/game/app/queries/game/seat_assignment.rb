module Game
  module SeatAssignment
    def self.call(race, percentiles: stored_percentiles)
      holders = race.transform_values { it.first&.player_id }
      left = Services::KEYS.index_with { Set.new }
      while (player_id = doubled(holders))
        kept = best_service(player_id, holders, race, percentiles)
        holders.select { |service, holder| holder == player_id && service != kept }.each_key do |service|
          left.fetch(service) << player_id
          holders[service] = next_candidate(race.fetch(service), left.fetch(service))
        end
      end
      ordered(race, holders)
    end

    def self.seats(assignment) = assignment.transform_values { it.first&.player_id }

    def self.stored_percentiles
      ServiceStanding.pluck(:player_id, :service, :percentile).to_h { |player_id, service, percentile| [ [ player_id, service ], percentile ] }
    end

    def self.doubled(holders)
      Services::KEYS.filter_map { holders.fetch(it) }.then { |ids| ids.find { |id| ids.count(id) > 1 } }
    end

    def self.best_service(player_id, holders, race, percentiles)
      held = Services::KEYS.select { holders.fetch(it) == player_id }
      held.max_by { |service| [ percentiles.fetch([ player_id, service ], -1), lead(race.fetch(service), player_id), -Services::KEYS.index(service) ] }
    end

    def self.lead(standings, player_id)
      index = standings.index { it.player_id == player_id }
      standings.fetch(index).figure - (standings[index + 1]&.figure || 0)
    end

    def self.next_candidate(standings, left)
      standings.find { !left.include?(it.player_id) }&.player_id
    end

    def self.ordered(race, holders)
      seated = holders.values.compact
      race.to_h do |service, standings|
        holder = holders.fetch(service)
        [ service, standings.select { it.player_id == holder } + standings.reject { it.player_id == holder || seated.include?(it.player_id) } ]
      end
    end

    private_class_method :stored_percentiles, :doubled, :best_service, :lead, :next_candidate, :ordered
  end
end
