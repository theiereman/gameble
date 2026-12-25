module Game
  module Missions
    module Sources
      RECORDED = {
        capsule_opened: RecordedRows.new(event: Game::PackOpened, player_keys: %i[player_id], time: :opened_at,
          row: ->(data) { { id: data.fetch(:pack_id) } }, rows: ->(player_id) { Pack.regular.where(player_id:) }),
        trade_accepted: RecordedRows.new(event: Game::TradeAccepted, player_keys: %i[proposer_id recipient_id], time: :closed_at,
          row: ->(data) { { id: data.fetch(:trade_id) } }, rows: ->(player_id) { Trade.accepted_by(player_id) },
          players: ->(trades) { trades.pluck(:proposer_id, :recipient_id).flatten }),
        duel_ended: RecordedRows.new(event: Game::DuelFinished, player_keys: %i[challenger_id opponent_id], time: :ended_at,
          row: ->(data) { { id: data.fetch(:duel_id) } }, rows: ->(player_id) { Duel.against_players.played_out_by(player_id) },
          players: ->(duels) { duels.joins(:seats).pluck(DuelSeat.arel_table[:player_id]) }),
        pixel_played: RecordedRows.new(event: Game::DailyPixelAnswered, player_keys: %i[player_id], time: :finished_at,
          row: ->(data) { { puzzle_id: data.fetch(:puzzle_id) } }, rows: ->(player_id) { PixelPlay.where(player_id:) }),
        practice_ended: RecordedRows.new(event: Game::DuelFinished, player_keys: %i[challenger_id], time: :ended_at,
          row: ->(data) { { id: data.fetch(:duel_id) } }, rows: ->(player_id) { Duel.practice.played_out_by(player_id) })
      }.freeze

      ALL = RECORDED.merge(
        friends_traded_with: DistinctPlayers.new(source: RECORDED.fetch(:trade_accepted)),
        cards_entrusted: MarketFigure.new(question: :entrusted_copies),
        sale_opened: MarketFigure.new(question: :listings_opened)
      ).freeze

      EVENTS = RECORDED.values.map(&:event).uniq.freeze

      def self.fetch(action) = ALL.fetch(action)

      def self.following(published) = RECORDED.select { |_, source| published.is_a?(source.event) }
    end
  end
end
