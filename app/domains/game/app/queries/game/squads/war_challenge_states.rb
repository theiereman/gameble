module Game
  module Squads
    # What stands in the way of a new war challenge to each opposing member: one already sent that would not have lapsed yet, or a live duel in progress.
    module WarChallengeStates
      def self.for(player, war, others, now: Time.current)
        return {} if player.nil? || war.nil? || others.empty?

        ids = others.map(&:id)
        sent = sent_to(player, war, ids, now)
        busy = DuelSeat.where(player_id: ids, mode: "live", status: %w[seated invited]).pluck(:player_id)
        ids.to_h { |id| [ id, (:sent if sent.include?(id)) || (:busy if busy.include?(id)) ] }.compact
      end

      def self.sent_to(player, war, ids, now)
        window = Duel.where(squad_war_id: war.id, started_at: nil)
          .where("(mode = 'live' AND created_at > :live) OR (mode = 'deferred' AND created_at > :deferred)", live: now - DuelClock::ACCEPT, deferred: now - DuelClock::DEFERRED_START)
        mine = DuelSeat.where(duel_id: window.select(:id), role: "challenger", player_id: player.id).select(:duel_id)
        DuelSeat.where(duel_id: mine, role: "opponent", player_id: ids).pluck(:player_id).to_set
      end
      private_class_method :sent_to
    end
  end
end
