module Game
  module PendingChallenge
    def self.sent(player) = find(player, "seated", "challenger")

    def self.received(player) = find(player, "invited", "opponent")

    def self.find(player, status, role)
      return if player.nil?

      seats = DuelSeat.where(player_id: player.id, mode: "live", status:, role:).select(:duel_id)
      Duel.includes(:seats).where(id: seats, state: "challenged", rules_version: DuelRules::V2::VERSION)
        .where("move_deadline_at > ?", Time.current).first
    end
    private_class_method :find
  end
end
