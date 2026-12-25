module Game
  module Missions
    Mission = Data.define(:key, :target, :action) do
      def count(player, window) = [ Sources.fetch(action).count(player, window), target ].min
    end
  end
end
