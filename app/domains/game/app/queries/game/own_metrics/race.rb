module Game
  module OwnMetrics
    Race = Data.define(:service, :closing_season, :state, :entries, :ahead_gap, :behind_gap) do
      def rank = entries.find(&:me)&.rank

      def self.for(player, focus, now:, dormant:)
        closing = (Catalog::SeasonFacts.call.published.maximum(:number) || 0) + 1
        return new(focus.service, closing, :ineligible, [], nil, nil) if (focus.grade || 0) < Services::SEATED_GRADE

        standings = SeatAssignment.call(SeatRace.call(from: Catalog::PublishedSeason.call&.published_at, to: now)).fetch(focus.service)
        return new(focus.service, closing, (dormant ? :dormant : :vacant), [], nil, nil) if standings.empty?

        mine = standings.index { it.player_id == player.id }
        positions = mine ? [ 0, mine, mine + 1 ].uniq.select { it < standings.size } : [ 0 ]
        entries = entries_at(player, standings, positions, mine)
        new(focus.service, closing, race_state(mine, dormant), entries, ahead_gap(standings, mine), behind_gap(standings, mine))
      end

      def self.race_state(mine, dormant) = mine ? :running : (dormant ? :dormant : :outside)

      def self.entries_at(player, standings, positions, mine)
        players = Accounts::PlayerDirectory.call.where(id: standings.values_at(*positions).map(&:player_id)).index_by(&:id)
        positions.map do |position|
          racer = players.fetch(standings[position].player_id)
          Race::Entry.new(position + 1, racer, standings[position].figure, position == mine, ProfileAccess.visible?(player, racer))
        end
      end

      def self.ahead_gap(standings, mine) = (standings.first.figure - standings[mine].figure if mine&.positive?)

      def self.behind_gap(standings, mine) = (standings[mine].figure - standings[mine + 1].figure if mine && standings[mine + 1])

      private_class_method :race_state, :entries_at, :ahead_gap, :behind_gap
    end

    Race::Entry = Data.define(:rank, :player, :figure, :me, :shown)
  end
end
