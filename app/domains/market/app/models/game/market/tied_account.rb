module Game
  module Market
    class TiedAccount < ApplicationRecord
      self.table_name = "game_market_tied_accounts"

      validates :signal, inclusion: { in: ->(_) { AltSignals::TYING } }
    end
  end
end
