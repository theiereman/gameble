module Game
  module Market
    class AltSignal < ApplicationRecord
      self.table_name = "game_market_alt_signals"

      validates :signal, inclusion: { in: ->(_) { AltSignals::SIGNALS } }
    end
  end
end
