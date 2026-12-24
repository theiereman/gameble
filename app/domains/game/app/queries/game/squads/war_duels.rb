module Game
  module Squads
    # The finished duels of a war, whoever played them: a list for the war screen and one duel read by a squad that fought that war.
    module WarDuels
      def self.of(war) = finished(DuelRules.turn_versions).where(squad_war_id: war.id).preload(:seats).order(ended_at: :desc, id: :desc)

      # The duel and the seat the squad's own member held, or nil when the squad was not in that war or the duel cannot be read turn by turn.
      def self.find(squad, token)
        duel = finished(DuelRules.of_kind(:lanes)::VERSION).includes(:seats).find_by(token:, squad_war_id: SquadWarSide.where(squad_id: squad.id).select(:war_id))
        return unless duel

        side = SquadWarSide.find_by!(squad_id: squad.id, war_id: duel.squad_war_id)
        ours = SquadWarMember.where(side:).pluck(:player_id)
        seat = duel.seats.find { ours.include?(it.player_id) }
        [ duel, seat ] if seat
      end

      def self.finished(rules_version)
        Duel.where(state: "finished", rules_version:).where.not(mode: "practice").where.not(ending: "removed")
      end
      private_class_method :finished
    end
  end
end
