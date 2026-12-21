module Game
  module Squads
    # The war a squad is in: the running one whose window has opened. An ended war not yet settled reads settling.
    module CurrentWar
      Row = Data.define(:war, :opponent, :settling) do
        def settling? = settling
      end

      def self.for(squad, now: Time.current)
        war = SquadWar.running.where(starts_at: ..now).joins(:sides).where(game_squad_war_sides: { squad_id: squad.id }).order(starts_at: :desc).first
        return unless war

        Row.new(war:, opponent: war.opponent_of(squad), settling: now >= war.ends_at)
      end

      def self.sat_out_reason(squad, now: Time.current) = SquadSitOut.where(squad_id: squad.id, starts_at: Squads.week_start(now)).pick(:reason)&.to_sym

      def self.unpaired_reason(squad, now: Time.current) = sat_out_reason(squad, now:) || :odd
    end
  end
end
