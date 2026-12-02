module Game
  module Handlers
    # A player who has never had the game decks gets them once a job has seen their collection grow enough to field one.
    module GameDecks
      EVENTS = {
        Game::PackOpened => [ :player_id ],
        Game::TradeAccepted => [ :proposer_id, :recipient_id ],
        Game::Market::AuctionSold => [ :winner_id ],
        Game::Market::OrderServed => [ :buyer_id ],
        Game::Market::ArchivePurchased => [ :player_id ]
      }.freeze

      def self.call(event)
        ids = NamedPlayers.of(event, EVENTS)
        (ids - PlayerState.where(player_id: ids).where.not(game_decks_created_at: nil).pluck(:player_id)).each { CreateGameDecksJob.perform_later(it) }
      end
    end
  end
end
