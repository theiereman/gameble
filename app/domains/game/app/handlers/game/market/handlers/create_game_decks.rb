module Game
  module Market
    module Handlers
      module CreateGameDecks
        PLAYERS = {
          Game::Market::AuctionSold => [ :winner_id ],
          Game::Market::OrderServed => [ :buyer_id ],
          Game::Market::ArchivePurchased => [ :player_id ]
        }.freeze
        EVENTS = PLAYERS.keys.freeze

        def self.call(event)
          Game::Handlers::GameDecks.create_for(Game::Handlers::NamedPlayers.of(event, PLAYERS))
        end
      end
    end
  end
end
