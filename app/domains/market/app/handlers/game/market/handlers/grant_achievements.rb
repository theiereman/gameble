module Game
  module Market
    module Handlers
      module GrantAchievements
        PLAYERS = {
          Game::Market::AuctionSold => [ :seller_id, :winner_id ],
          Game::Market::CardsEntrusted => [ :player_id ],
          Game::Market::OrderServed => [ :buyer_id, :seller_id ],
          Game::Market::WantedChoicesApplied => Game::Market::WantedChoicesApplied.method(:player_ids),
          Game::Market::ArchivePurchased => [ :player_id ]
        }.freeze
        EVENTS = PLAYERS.keys.freeze

        def self.call(event)
          NamedPlayers.of(event, PLAYERS).then { Game::ScheduleAchievementGrants.call(it) }
        end
      end
    end
  end
end
