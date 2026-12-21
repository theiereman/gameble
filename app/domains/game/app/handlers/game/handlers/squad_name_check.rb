module Game
  module Handlers
    # A squad name set or changed is screened once its transaction commits, never within it.
    module SquadNameCheck
      EVENTS = [ Game::SquadCreated, Game::SquadRenamed ].freeze

      def self.call(event)
        squad_token, name_key = event.data.values_at(:squad_token, :name_key)
        ActiveRecord.after_all_transactions_commit { Squads::CheckSquadNameJob.perform_later(squad_token, name_key) }
      end
    end
  end
end
