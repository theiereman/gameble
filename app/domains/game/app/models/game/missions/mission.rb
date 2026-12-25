module Game
  module Missions
    Mission = Data.define(:key, :target, :action, :figure) do
      def initialize(action:, figure: action, **) = super

      def count(player, window) = [ Sources.fetch(figure).count(player, window), target ].min
    end
  end
end
