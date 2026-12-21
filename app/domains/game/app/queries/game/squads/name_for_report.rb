module Game
  module Squads
    # A squad name as the reporter is shown it, with the player who answers for it: the squad's current leader.
    module NameForReport
      Subject = Data.define(:player, :token, :text)

      def self.call(reporter, squad_token)
        squad = SquadByToken.call(squad_token)
        return Dry::Monads::Failure(:squad_not_found) unless squad && reporter && shown?(reporter, squad)

        leader = Accounts::PlayerDirectory.call.find_by(id: squad.leader_id)
        leader ? Dry::Monads::Success(Subject.new(player: leader, token: squad.token, text: squad.name)) : Dry::Monads::Failure(:squad_not_found)
      end

      def self.shown?(reporter, squad)
        return false if DisplayName.hidden?(squad)

        squad.public? || SquadMembership.member?(reporter, squad) || SquadInvitation.waiting.exists?(squad_id: squad.id, invitee_id: reporter.id)
      end
      private_class_method :shown?
    end
  end
end
