module Game
  module Market
    module Handlers
      module DropReachedGoals
        PLAYERS = {
          Game::Market::AuctionSold => [ :winner_id ],
          Game::Market::OrderServed => [ :buyer_id ],
          Game::Market::WantedChoicesApplied => Game::Market::WantedChoicesApplied.method(:buyer_ids),
          Game::Market::ArchivePurchased => [ :player_id ]
        }.freeze
        EVENTS = PLAYERS.keys.freeze

        def self.call(event)
          Game::Goal.drop_reached(Game::Handlers::NamedPlayers.of(event, PLAYERS))
        end
      end
    end
  end
end
