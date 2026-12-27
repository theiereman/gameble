module Game
  module Missions
    MarketFigure = Data.define(:question) do
      def count(player, window) = MarketPort.public_send(question, player, window:)
    end
  end
end
