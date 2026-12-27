module Game
  module Missions
    DistinctPlayers = Data.define(:source) do
      def count(player, window) = source.others(player, window).uniq.size
    end
  end
end
