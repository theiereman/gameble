module Game
  module Squads
    class Departure < Operation
      LOCK_PASSES = 5

      def self.partner_ids(player)
        trades = Trade.in_progress.where(proposer_id: player.id).pluck(:recipient_id) + Trade.in_progress.where(recipient_id: player.id).pluck(:proposer_id)
        trades | challenge_partner_ids(player)
      end

      def self.challenge_partner_ids(player)
        own = DuelSeat.where(player_id: player.id, status: %w[invited seated]).select(:duel_id)
        pending = Duel.where(id: own, state: DuelClock::CHALLENGE_STATES).select(:id)
        DuelSeat.where(duel_id: pending).where.not(player_id: [ player.id, nil ]).distinct.pluck(:player_id)
      end

      def initialize(cancel_open_trades: CancelOpenTrades.new, end_challenges_of: EndChallengesOf.new)
        super()
        @cancel_open_trades = cancel_open_trades
        @end_challenges_of = end_challenges_of
      end

      def call(player:)
        player = step require_account(player)

        transaction do
          leave_war(player)
          partner_ids = step lock_partners(player)
          partner_ids.each do |partner_id|
            partner = Accounts::PlayerById.call(partner_id)
            next if partner.nil? || Connections.connected?(player, partner)

            step @end_challenges_of.call(player:, partner:)
            step @cancel_open_trades.call(player:, partner:)
          end
          player
        end
      end

      class Silent < Departure
        include Game::Silent

        def initialize(cancel_open_trades: CancelOpenTrades::Silent.new, end_challenges_of: EndChallengesOf::Silent.new) = super
      end

      private

      def leave_war(player)
        seats = WarSeat.rows_of(player)
        return if seats.empty?

        SquadWar.where(id: seats.joins(:side).select("game_squad_war_sides.war_id")).order(:id).lock.pluck(:id)
        seats.update_all(left_at: Time.current)
      end

      def lock_partners(player)
        locked = []
        LOCK_PASSES.times do
          wanted = self.class.partner_ids(player)
          TradeLocks.players(player.id, *wanted)
          return Success(wanted) if (wanted - locked).empty?

          locked |= wanted
        end
        Failure(:partners_changing)
      end
    end
  end
end
