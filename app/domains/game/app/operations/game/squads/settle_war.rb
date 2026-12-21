module Game
  module Squads
    # Settles a war once its end and the grace have passed: each side's figures, the winner and what decided it, stored for good.
    # It writes no row of a player; the handler of the event hears the result out.
    class SettleWar < ApplicationOperation
      def call(war:, now: Time.current)
        transaction do
          war = lock(war)
          next war if war.settled?

          step due(war, now)
          verdict = WarVerdict.of(WarFigures.for(war))
          record(war, verdict, now)
          step publish(SquadWarSettled.new(data: { war_token: war.token }), stream_name: "Game::SquadWars")
          war
        end
      end

      private

      def lock(war)
        Squad.lock.where(id: SquadWarSide.where(war_id: war.id).select(:squad_id)).order(:id).to_a
        SquadWar.lock.find(war.id)
      end

      def due(war, now) = now >= war.ends_at + SETTLEMENT_GRACE ? Success() : Failure(:war_not_ended)

      def record(war, verdict, now)
        verdict.fronts_won.each do |figures, fronts|
          figures.side.update!(duels: figures.duels, capsules: figures.capsules, sales: figures.sales, fronts_won: fronts, share: verdict.shares.fetch(figures))
        end
        war.update!(status: "settled", winner_side_id: verdict.winner.side.id, decided_by: verdict.decided_by.to_s, settled_at: now)
      end
    end
  end
end
