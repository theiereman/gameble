module Game
  module Market
    module Handlers
      module EraseLibraryWanted
        def self.call(event)
          return if event.data.fetch(:enabled)

          player = Accounts::PlayerById.call(event.data.fetch(:player_id))
          Game::BankLock.acquire(player.id)
          RefreshWanted.call(player)
        end
      end
    end
  end
end
