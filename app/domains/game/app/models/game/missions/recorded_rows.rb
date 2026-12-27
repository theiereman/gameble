module Game
  module Missions
    RecordedRows = Data.define(:event, :player_keys, :row, :rows, :time, :players) do
      def initialize(players: nil, **) = super

      def count(player, window) = players ? others(player, window).size : within(player, window).count

      def others(player, window) = untied(players.call(within(player, window)) - [ player.id ], player)

      def moments(published)
        published.data.values_at(*player_keys).compact.uniq.filter_map do |player_id|
          at = rows.call(player_id).where(row.call(published.data)).pick(time)
          [ player_id, at ] if at
        end
      end

      private

      def within(player, window) = rows.call(player.id).where(time => window)

      def untied(others, player) = others.empty? ? others : others - MarketPort.tied_accounts(player)
    end
  end
end
