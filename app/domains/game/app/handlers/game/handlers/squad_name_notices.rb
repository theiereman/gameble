module Game
  module Handlers
    # The leader's bell line about a hidden name: first hidden for review, then refused. A name staff dismiss loses its line.
    module SquadNameNotices
      EVENTS = [ Game::SquadNameReviewed, Game::SquadNameConfirmed, Game::SquadNameDismissed ].freeze

      def self.call(event)
        squad = Squad.find_by!(token: event.data.fetch(:squad_token))
        case event
        when Game::SquadNameReviewed then SquadNotice.write(squad.leader_id, "name_hidden", squad.token) if squad.name_review == "flagged"
        when Game::SquadNameConfirmed then SquadNotice.write(squad.leader_id, "name_hidden", squad.token)
        else SquadNotice.where(kind: "name_hidden", subject_token: squad.token).delete_all
        end
      end
    end
  end
end
