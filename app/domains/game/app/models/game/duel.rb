module Game
  class Duel < ApplicationRecord
    self.table_name = "game_duels"
    self.ignored_columns += %w[practice bot_archetype]

    has_secure_token :token, length: 24

    has_many :seats, class_name: "Game::DuelSeat", inverse_of: :duel, dependent: nil
    has_many :rounds, -> { order(:number) }, class_name: "Game::DuelRound", inverse_of: :duel, dependent: nil
    has_many :stakes, class_name: "Game::DuelStake", inverse_of: :duel, dependent: nil
    has_many :shots, -> { order(:number) }, class_name: "Game::DuelShot", inverse_of: :duel, dependent: nil

    has_many :placements, -> { order(:turn, :role, :position) }, class_name: "Game::DuelPlacement", inverse_of: :duel, dependent: nil

    scope :practice, -> { where(mode: "practice") }

    def started? = state == "active" || state == "finished"

    def deferred? = mode == "deferred"

    def practice? = mode == "practice"

    def kind = DuelRules.for(rules_version)::KIND

    def shooting? = kind == :shooting

    def lanes? = kind == :lanes

    def days_per_move = lanes? ? turn_days : shot_days

    def current_rules? = rules_version == DuelRules.current

    def cards(role) = (self[:"#{role}_cards"] || []).map { DuelCard.from_snapshot(it) }

    def draw_order(role) = self[:"#{role}_draw_order"] || []

    def rules = DuelRules.new(self, rounds.to_a)

    def clock = DuelClock.new(self, seats)

    def seat_of(player) = player && seats.find { it.player_id == player.id }

    def snapshot(role) = self[:"#{role}_cards"].map { it.symbolize_keys }

    def engine_start
      cards = DuelRules.shooting::ROLES.index_with { |role| snapshot(role).map { DuelRules.shooting::Card.new(attack: it[:attack], defence: it[:defence]) } }
      DuelRules.shooting.start(first_shooter: first_caller.to_sym, **cards)
    end

    def engine_shots = shots.map { shot_of(it) }

    def engine_state
      state = DuelRules.shooting.replay(engine_start, engine_shots)
      return state if state.over? || !%w[absence removed].include?(ending)

      DuelRules.shooting.lose(state, DuelRules.shooting.other(result.to_sym), ending.to_sym)
    end

    private

    def shot_of(row)
      return DuelRules.shooting::Shot.pass(row.shooter.to_sym) if row.passed

      DuelRules.shooting::Shot.new(shooter: row.shooter.to_sym, card: row.card_index, target: row.target_index, roll: row.roll, seum: row.seum)
    end
  end
end
