module Game
  class Duel < ApplicationRecord
    self.table_name = "game_duels"
    self.ignored_columns += %w[practice bot_archetype shot_days challenger_life opponent_life shooter clock_restarted_move]

    has_secure_token :token, length: 24

    belongs_to :squad_war, class_name: "Game::SquadWar", optional: true

    has_many :seats, class_name: "Game::DuelSeat", inverse_of: :duel, dependent: nil
    has_many :rounds, -> { order(:number) }, class_name: "Game::DuelRound", inverse_of: :duel, dependent: nil
    has_many :stakes, class_name: "Game::DuelStake", inverse_of: :duel, dependent: nil
    has_many :placements, -> { order(:turn, :role, :position) }, class_name: "Game::DuelPlacement", inverse_of: :duel, dependent: nil

    PLAYED_OUT = %w[points spent].freeze

    scope :practice, -> { where(mode: "practice") }
    scope :against_players, -> { where.not(mode: "practice") }
    scope :played_out_by, ->(player_id) { where(ending: PLAYED_OUT, id: DuelSeat.where(player_id:).select(:duel_id)) }

    def started? = state == "active" || state == "finished"

    def deferred? = mode == "deferred"

    def practice? = mode == "practice"

    def kind = DuelRules.for(rules_version)::KIND

    def shooting? = kind == :shooting

    def lanes? = kind == :lanes

    def arena? = kind == :arena

    def turns? = DuelRules::TURN_KINDS.include?(kind)

    def current_rules? = rules_version == DuelRules.current

    def awaited_turn = state == "active" ? revealed_turns + 1 : 0

    def placed?(role, turn = awaited_turn) = placements.any? { it.turn == turn && it.role == role.to_s }

    def job_stamp = turns? ? awaited_turn : move_number

    def cards(role) = (self[:"#{role}_cards"] || []).map { DuelCard.from_snapshot(it) }

    def draw_order(role) = self[:"#{role}_draw_order"] || []

    def rules = DuelRules.new(self, rounds.to_a)

    def clock = DuelClock.new(self, seats)

    def seat_of(player) = player && seats.find { it.player_id == player.id }

    def snapshot(role) = self[:"#{role}_cards"].map { it.symbolize_keys }

    def revealed_board
      rules = DuelRules.for(rules_version)
      turns = (1..revealed_turns).map { |turn| rules::ROLES.index_with { placements_of(turn, it) } }
      rules.replay(arena? ? arena_start(rules) : lanes_start(rules), turns)
    end

    private

    def lanes_start(rules)
      cards = rules::ROLES.index_with { |role| snapshot(role).map { rules::Card.new(attack: it[:attack], defence: it[:defence]) } }
      rules.start(mode: mode.to_sym, **cards)
    end

    def arena_start(rules)
      cards = rules::ROLES.index_with { |role| snapshot(role).map { ArenaSnapshot.card(it) } }
      rules.start(mode: mode.to_sym, **cards, decks: rules::ROLES.index_with { draw_order(it) },
        pile: guided? ? GuidedDuel::PILE : rules::PILE)
    end

    def placements_of(turn, role)
      rows = placements.select { it.turn == turn && it.role == role.to_s }
      return if rows.empty?

      placement = DuelRules.for(rules_version)::Placement
      rows.reject(&:no_card?).map { arena? ? placement.new(card: it.card_index, slot: it.lane - 1) : placement.new(card: it.card_index, lane: it.lane) }
    end
  end
end
