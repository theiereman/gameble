module Game
  module Squads
    # One pair: a war between two squads, one side each, and a roster row for every member seated and active by the Monday.
    class PairWar < ApplicationOperation
      def call(squad_a:, squad_b:, starts_at:)
        transaction do
          squads = lock_squads([ squad_a, squad_b ])
          step open_to_war(squads, starts_at)
          war = SquadWar.create!(starts_at:, ends_at: starts_at + SquadWar::DURATION)
          squads.each { seat_side(war, it) }
          step publish(SquadWarStarted.new(data: { war_token: war.token }), stream_name: "Game::SquadWars")
          war
        end
      end

      private

      def lock_squads(squads) = Squad.lock.where(id: squads.map(&:id)).order(:id).to_a

      def open_to_war(squads, starts_at)
        return Failure(:squad_dissolved) if squads.size < 2 || squads.any?(&:dissolved?)

        SquadWarSide.exists?(squad_id: squads.map(&:id), starts_at:) ? Failure(:already_paired) : Success()
      end

      def seat_side(war, squad)
        side = SquadWarSide.create!(war:, starts_at: war.starts_at, squad:)
        players = SquadMember.where(squad_id: squad.id, joined_at: ..war.starts_at, player_id: ActiveMembers.as_of(war.starts_at)).pluck(:player_id)
        SquadWarMember.insert_all(players.map { { side_id: side.id, starts_at: war.starts_at, player_id: it } }) if players.any?
      end
    end
  end
end
