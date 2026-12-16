module Game
  module Squads
    # The week's head-to-head: how a player stands against each opposing member in the war's own finished duels.
    module WarHeadToHead
      def self.against(player, war, others)
        return {} if player.nil? || war.nil? || others.empty?

        finished = Duel.where(squad_war_id: war.id, state: "finished").where.not(mode: "practice").where.not(ending: "removed")
        mine = DuelSeat.where(duel_id: finished.select(:id), player_id: player.id).pluck(:duel_id, :role).to_h
        theirs = DuelSeat.where(duel_id: mine.keys, player_id: others.map(&:id)).pluck(:duel_id, :player_id)
        results = finished.where(id: mine.keys).pluck(:id, :result).to_h
        tallies = theirs.group_by(&:last).transform_values { |rows| rows.map { |duel_id, _| outcome(results[duel_id], mine[duel_id]) }.tally }
        others.to_h { [ it.id, record(tallies.fetch(it.id, {})) ] }
      end

      def self.outcome(result, role)
        return :draws if result == "draw"

        result == role ? :wins : :losses
      end

      def self.record(tally) = DuelRecord::Record.new(wins: tally.fetch(:wins, 0), losses: tally.fetch(:losses, 0), draws: tally.fetch(:draws, 0))
      private_class_method :outcome, :record
    end
  end
end
