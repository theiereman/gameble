module Game
  module Missions
    module Catalogue
      ALL = [
        Mission.new(key: "capsules", target: 20, event: Game::PackOpened, player_keys: %i[player_id],
          source: ->(data) { { id: data.fetch(:pack_id) } }, rows: ->(player_id) { Pack.regular.where(player_id:) }, time: :opened_at),
        Mission.new(key: "daily_pixel", target: 1, event: Game::DailyPixelAnswered, player_keys: %i[player_id],
          source: ->(data) { { puzzle_id: data.fetch(:puzzle_id) } }, rows: ->(player_id) { PixelPlay.where(player_id:) }, time: :finished_at),
        Mission.new(key: "practice_duel", target: 1, event: Game::DuelFinished, player_keys: %i[challenger_id],
          source: ->(data) { { id: data.fetch(:duel_id) } }, rows: ->(player_id) { Duel.practice.played_out_by(player_id) }, time: :ended_at)
      ].index_by(&:key).freeze

      EVENTS = ALL.values.map(&:event).uniq.freeze

      def self.fetch(key) = ALL.fetch(key)
    end
  end
end
