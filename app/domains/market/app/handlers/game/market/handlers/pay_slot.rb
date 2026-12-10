module Game
  module Market
    module Handlers
      # The PiCoins of a slot bought leave circulation within the purchase, at the price the buyer read.
      module PaySlot
        def self.call(event)
          data = event.data
          price = data.fetch(:price)
          return if price.zero?

          Ledger.post(Ledger::Entry.new(player_id: data.fetch(:player_id), kind: :slot_purchase, available_delta: -price, settings_id: data.fetch(:settings_id)))
        end
      end
    end
  end
end
