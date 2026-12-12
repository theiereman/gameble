module Game
  module Handlers
    module GoalsReached
      PLAYERS = {
        Game::PackOpened => [ :player_id ],
        Game::TradeAccepted => [ :proposer_id, :recipient_id ],
        Game::DuelFinished => [ :challenger_id, :opponent_id ],
        Game::CustomSetEdited => [ :player_id ]
      }.freeze
      EVENTS = PLAYERS.keys.freeze

      def self.call(event)
        DropReachedGoals.call(NamedPlayers.of(event, PLAYERS))
      end

      def self.removed(aftermath)
        DropReachedGoals.call(aftermath.finished_player_ids)
      end
    end
  end
end
