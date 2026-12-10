module Game
  # What a player's removal left in the database since the event that announced it: the duels it ended, the set tiers
  # a duel won by the removal paid out, and the players who received the season allocation while the pot was settled.
  module RemovalAftermath
    EVENTS = [ Accounts::PlayerBanned, Accounts::PlayerDeleted, Accounts::VisibilityChanged ].freeze

    Tier = Data.define(:player_id, :set_id, :tier, :reached_at) do
      def complete? = tier == "complete"
    end

    Result = Data.define(:endings, :tiers, :allocated_player_ids) do
      def finished = endings.select(&:finished?)

      def finished_player_ids = finished.flat_map { [ it.challenger_id, it.opponent_id ] }.compact.uniq

      def completed_tiers = tiers.select(&:complete?)

      def empty? = endings.empty?
    end

    NONE = Result.new(endings: [], tiers: [], allocated_player_ids: []).freeze

    def self.call(event)
      return NONE if event.is_a?(Accounts::VisibilityChanged) && event.data.fetch(:visibility) != "private"

      since = event.metadata.fetch(:timestamp)
      endings = DuelsEndedByRemoval.call(player_id: event.data.fetch(:player_id), since:, released: event.is_a?(Accounts::PlayerDeleted))
      finished = endings.select(&:finished?)
      Result.new(endings:, tiers: tiers_paid(finished, since), allocated_player_ids: allocated(finished, since))
    end

    def self.tiers_paid(finished, since)
      winners = finished.filter_map(&:winner_id)
      return [] if winners.empty?

      SetTier.where(player_id: winners, reached_by: "trade", reached_at: since.floor(6)..).order(:id)
        .map { Tier.new(player_id: it.player_id, set_id: it.set_id, tier: it.tier, reached_at: it.reached_at) }
    end

    def self.allocated(finished, since)
      ids = finished.flat_map { [ it.challenger_id, it.opponent_id ] }.compact.uniq
      return [] if ids.empty?

      PlayerState.where(player_id: ids, updated_at: since.floor(6)..).where.not(allocation_received_season: nil).order(:player_id).pluck(:player_id)
    end

    private_class_method :tiers_paid, :allocated
  end
end
