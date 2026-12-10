module Game
  module SetStandings
    def self.measured(set_id:, held:, total:, tiers:) = SetStanding.measured(set_id:, held:, total:, tiers:)

    def self.unstarted(set_id:, total:, tiers:) = SetStanding.unstarted(set_id:, total:, tiers:)
  end
end
