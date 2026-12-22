module Game
  module Market
    module Handlers
      module WantedRefresh
        PLAYERS = {
          Game::PackOpened => [ :player_id ],
          Game::TradeAccepted => [ :proposer_id, :recipient_id ],
          Game::DuelFinished => [ :challenger_id, :opponent_id ],
          Game::Market::AuctionSold => [ :seller_id, :winner_id ],
          Game::Market::OrderServed => [ :buyer_id, :seller_id ],
          Game::Market::WantedChoicesApplied => ->(data) { Game::Market::WantedChoicesApplied.player_ids(data) + Game::Market::ConvertedOrders.owner_ids(data) },
          Game::Market::CardListed => ->(data) { Game::Market::ConvertedOrders.owner_ids(data) },
          Game::Market::CardsEntrusted => [ :player_id ],
          Game::Market::ArchivePurchased => [ :player_id ],
          Game::GoalAdded => [ :player_id ],
          Game::GoalRemoved => [ :player_id ],
          Game::SlotBought => ->(data) { data.fetch(:goal_id) ? [ data.fetch(:player_id) ] : [] },
          Game::CustomSetEdited => [ :player_id ],
          Game::CustomSetDeleted => [ :player_id ],
          Game::CustomSetUnfollowed => [ :player_id ],
          Game::SharedGoalsRechecked => [ :player_id ],
          Game::LibrarySetSynced => [ :player_id ],
          Game::Market::OrderPlaced => [ :player_id ],
          Game::Market::OrderRepriced => [ :player_id ],
          Game::Market::OrderCancelled => [ :player_id ],
          Game::Market::OrderExpired => [ :player_id ],
          Game::Market::OrderWithdrawn => [ :player_id ]
        }.freeze
        EVENTS = PLAYERS.keys.freeze

        def self.call(event)
          refresh(NamedPlayers.of(event, PLAYERS))
        end

        def self.removed(aftermath)
          refresh(aftermath.finished_player_ids)
        end

        def self.refresh(player_ids)
          players = Accounts::PlayerDirectory.call.in_good_standing.where(id: player_ids).order(:id).pluck(:id)
          PendingWantedRefresh.mark(players).each { RefreshWantedJob.perform_later(it) }
        end
        private_class_method :refresh
      end
    end
  end
end
