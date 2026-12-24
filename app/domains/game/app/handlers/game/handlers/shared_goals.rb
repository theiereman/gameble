module Game
  module Handlers
    # A set changed or left the sight of the players who aim at it: each of them is checked again in a job of their own.
    module SharedGoals
      SET_EVENTS = [ Game::CustomSetEdited, Game::CustomSetHidden, Game::CustomSetNameRefused ].freeze
      EVENTS = [ *SET_EVENTS, Game::CustomSetDeleted, Game::FriendRemoved, Game::SquadLeft, Game::SquadMemberRemoved, Accounts::VisibilityChanged, Accounts::PlayerBanned ].freeze

      def self.call(event)
        holders(event).each { RecheckSharedGoalsJob.perform_later(it) }
      end

      def self.holders(event)
        data = event.data
        case event
        when *SET_EVENTS then SharedGoalHolders.of_set(data.fetch(:custom_set_id))
        when Game::CustomSetDeleted then data.fetch(:goal_player_ids)
        when Game::FriendRemoved then SharedGoalHolders.around([ data.fetch(:player_id), data.fetch(:friend_id) ])
        when Game::SquadLeft, Game::SquadMemberRemoved then SharedGoalHolders.around(data.fetch(:player_ids))
        else SharedGoalHolders.around([ data.fetch(:player_id) ])
        end
      end
      private_class_method :holders
    end
  end
end
