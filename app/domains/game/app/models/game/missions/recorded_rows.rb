module Game
  module Missions
    RecordedRows = Data.define(:event, :player_keys, :row, :rows, :time, :players) do
      def initialize(players: nil, **) = super

      def count(player, window)
        counted = rows.call(player.id).where(time => window)
        players ? untied(players.call(counted) - [ player.id ], player).size : counted.count
      end

      def moments(published)
        published.data.values_at(*player_keys).compact.uniq.filter_map do |player_id|
          at = rows.call(player_id).where(row.call(published.data)).pick(time)
          [ player_id, at ] if at
        end
      end

      private

      def untied(others, player) = others.empty? ? others : others - MarketPort.tied_accounts(player)
    end
  end
end
