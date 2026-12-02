module Game
  module OwnMetrics
    Race = Data.define(:service, :closing_season, :state, :entries, :ahead_gap, :behind_gap) do
      def self.for(player, focus, now:)
        closing = (Catalog::Season.published.maximum(:number) || 0) + 1
        return new(focus.service, closing, :ineligible, [], nil, nil) if (focus.grade || 0) < SeatRace::SEATED_GRADE

        standings = SeatRace.call(from: Catalog::PublishedSeason.call&.published_at, to: now).fetch(focus.service)
        return new(focus.service, closing, :vacant, [], nil, nil) if standings.empty?

        mine = standings.index { it.player_id == player.id }
        positions = mine ? [ 0, mine, mine + 1 ].uniq.select { it < standings.size } : [ 0 ]
        players = Accounts::Player.where(id: standings.values_at(*positions).map(&:player_id)).index_by(&:id)
        entries = positions.map { |position| Race::Entry.new(position + 1, players.fetch(standings[position].player_id), standings[position].figure, position == mine) }
        new(focus.service, closing, mine ? :running : :outside, entries, ahead_gap(standings, mine), behind_gap(standings, mine))
      end

      def self.ahead_gap(standings, mine) = (standings.first.figure - standings[mine].figure if mine&.positive?)

      def self.behind_gap(standings, mine) = (standings[mine].figure - standings[mine + 1].figure if mine && standings[mine + 1])

      private_class_method :ahead_gap, :behind_gap
    end

    Race::Entry = Data.define(:rank, :player, :figure, :me)
  end
end
