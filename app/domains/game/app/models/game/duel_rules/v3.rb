module Game
  class DuelRules
    module V3
      VERSION = 3
      KIND = :lanes
      ROLES = %i[challenger opponent].freeze
      LANES = 1..3
      TURNS = 4
      HAND = 4
      MOST_CARDS_A_TURN = 3
      LANE_PLACES = 3
      DECK_SIZES = 8..12
      DECK_BUDGET = 85
      TURN_BUDGETS = [ 20, 20, 21, 21 ].freeze
      DEFENCE_PRICES = [ 1, 2, 4, 5, 6 ].freeze
      DEFENCE_WEIGHT = 2

      GameDeckRecipe = Data.define(:size, :costs, :attack, :defence)
      GAME_DECKS = {
        "stars" => GameDeckRecipe.new(size: 8, costs: ..15, attack: 100, defence: 1),
        "cults" => GameDeckRecipe.new(size: 9, costs: ..14, attack: 1, defence: 100),
        "balanced" => GameDeckRecipe.new(size: 10, costs: ..13, attack: 4, defence: 5)
      }.freeze

      EmptyTurnRule = Data.define(:count, :in_a_row) do
        def loses?(empty_turns, turn)
          return false unless empty_turns.last == turn
          return empty_turns.size >= count unless in_a_row

          empty_turns.last(count) == ((turn - count + 1)..turn).to_a
        end
      end

      EMPTY_TURNS_THAT_LOSE = {
        live: EmptyTurnRule.new(count: 2, in_a_row: true),
        practice: EmptyTurnRule.new(count: 2, in_a_row: true),
        deferred: EmptyTurnRule.new(count: 2, in_a_row: false)
      }.freeze
      ENDINGS = %i[points absence removed].freeze
      LOSING_ENDINGS = %i[absence removed].freeze
      REFUSALS = %i[no_card too_many_cards card_not_in_hand lane_full over_turn_budget].freeze

      Card = Data.define(:attack, :defence) do
        def cost = V3.cost(attack, defence)
        def play_defence = defence * DEFENCE_WEIGHT
      end

      Placement = Data.define(:card, :lane)
      CardWear = Data.define(:card, :before, :after)
      LaneStrike = Data.define(:attack, :defence, :dealt, :wear)
      Turn = Data.define(:number, :placements, :lanes)

      Board = Data.define(:mode, :cards, :lanes, :wear, :out, :scores, :empty_turns, :turns, :ending, :result) do
        def revealed_turns = turns.size
        def turn = revealed_turns + 1
        def over? = !ending.nil?
        def budget = (V3.turn_budget(turn) unless over?)
        def lane(role, number) = lanes.fetch(role).fetch(number - LANES.first)
        def card(role, index) = cards.fetch(role).fetch(index)
        def defence_left(role, index) = card(role, index).play_defence - wear.fetch(role).fetch(index, 0)
        def placed(role) = turns.flat_map { (it.placements.fetch(role) || []).map(&:card) }
        def cards_out(role) = out.fetch(role).size
      end

      class DuelOver < StandardError
        def initialize(message = "the duel is over") = super
      end

      module_function

      def other(role) = role == :challenger ? :opponent : :challenger

      def cost(attack, defence)
        raise IndexError, "a card's defence is 1 to #{DEFENCE_PRICES.size}, not #{defence}" unless defence.between?(1, DEFENCE_PRICES.size)

        attack + DEFENCE_PRICES.fetch(defence - 1)
      end

      def deck_budget = DECK_BUDGET

      def game_deck_recipe(name) = GAME_DECKS.fetch(name.to_s)

      def turn_budget(turn)
        raise IndexError, "a duel has turns 1 to #{TURNS}, not #{turn}" unless turn.between?(1, TURNS)

        TURN_BUDGETS.fetch(turn - 1)
      end

      def start(mode:, challenger:, opponent:)
        raise ArgumentError, "no duel is played in mode #{mode.inspect}" unless EMPTY_TURNS_THAT_LOSE.key?(mode)

        cards = { challenger: challenger.dup, opponent: opponent.dup }
        cards.each_value { raise ArgumentError, "a deck holds #{DECK_SIZES} cards, not #{it.size}" unless DECK_SIZES.cover?(it.size) }
        frozen(Board.new(mode:, cards:, lanes: ROLES.index_with { LANES.map { [] } }, wear: ROLES.index_with { {} },
          out: ROLES.index_with { [] }, scores: ROLES.index_with { 0 }, empty_turns: ROLES.index_with { [] }, turns: [],
          ending: nil, result: nil))
      end

      def hand(board, role, draw_order) = (draw_order - board.placed(role)).first(HAND)

      def room?(board, hand, role)
        return false if board.over?

        LANES.any? { board.lane(role, it).size < LANE_PLACES } && hand.any? { board.card(role, it).cost <= board.budget }
      end

      def refusal(board, hand, role, cards)
        raise DuelOver if board.over?
        return (:no_card if room?(board, hand, role)) if cards.empty?
        return :too_many_cards if cards.size > MOST_CARDS_A_TURN

        indexes = cards.map(&:card)
        return :card_not_in_hand unless indexes.uniq.size == indexes.size && (indexes - hand).empty?
        return :lane_full unless lanes_take?(board, role, cards)

        :over_turn_budget if indexes.sum { board.card(role, it).cost } > board.budget
      end

      def reveal(board, challenger:, opponent:)
        raise DuelOver if board.over?

        placements = { challenger: challenger&.dup, opponent: opponent&.dup }
        joined = join(board, placements)
        strikes = LANES.map { strike(joined, it) }
        conclude(wear_down(joined, strikes).with(scores: scored(board, strikes), empty_turns: absences(board, placements),
          turns: board.turns + [ Turn.new(number: board.turn, placements:, lanes: strikes) ]))
      end

      def standing(board) = LANES.map { strike(board, it).dealt }

      def replay(board, turns) = turns.reduce(board) { |played, turn| reveal(played, **turn) }

      def lose(board, roles, ending)
        losers = Array(roles)
        raise DuelOver if board.over?
        raise ArgumentError, "a duel is lost by #{LOSING_ENDINGS.join(' or ')}, not #{ending.inspect}" unless LOSING_ENDINGS.include?(ending)
        raise ArgumentError, "a duel is lost by one or both of #{ROLES}, not #{roles.inspect}" unless seats?(losers)

        finish(board, ending, result_against(losers))
      end

      def lanes_take?(board, role, cards)
        cards.group_by(&:lane).all? do |lane, joining|
          lane.is_a?(Integer) && LANES.cover?(lane) && board.lane(role, lane).size + joining.size <= LANE_PLACES
        end
      end

      def join(board, placements)
        lanes = ROLES.index_with do |role|
          (placements.fetch(role) || []).each_with_object(board.lanes.fetch(role).map(&:dup)) do |placement, joined|
            joined.fetch(placement.lane - LANES.first) << placement.card
          end
        end
        board.with(lanes:)
      end

      def strike(board, number)
        attack = ROLES.index_with { |role| board.lane(role, number).sum { board.card(role, it).attack } }
        defence = ROLES.index_with { |role| board.lane(role, number).sum { board.defence_left(role, it) } }
        dealt = ROLES.index_with { |role| [ attack.fetch(role) - defence.fetch(other(role)), 0 ].max }
        wear = ROLES.index_with { |role| share(board, role, number, [ attack.fetch(other(role)), defence.fetch(role) ].min) }
        LaneStrike.new(attack:, defence:, dealt:, wear:)
      end

      def share(board, role, number, blow)
        cards = board.lane(role, number)
        left = cards.map { board.defence_left(role, it) }
        while blow.positive?
          left.each_index do |index|
            next if left[index].zero? || blow.zero?

            left[index] -= 1
            blow -= 1
          end
        end
        cards.zip(left).map { |card, after| CardWear.new(card:, before: board.defence_left(role, card), after:) }
      end

      def wear_down(board, strikes)
        worn = ROLES.index_with { |role| strikes.flat_map { it.wear.fetch(role) } }
        gone = worn.transform_values { |wears| wears.select { it.after.zero? }.map(&:card) }
        board.with(wear: ROLES.index_with { |role| added_wear(board.wear.fetch(role), worn.fetch(role)) },
          lanes: ROLES.index_with { |role| board.lanes.fetch(role).map { it - gone.fetch(role) } },
          out: ROLES.index_with { |role| board.out.fetch(role) + gone.fetch(role) })
      end

      def added_wear(wear, worn)
        worn.reject { it.before == it.after }.each_with_object(wear.dup) do |card, total|
          total[card.card] = total.fetch(card.card, 0) + card.before - card.after
        end
      end

      def scored(board, strikes) = ROLES.index_with { |role| board.scores.fetch(role) + strikes.sum { it.dealt.fetch(role) } }

      def absences(board, placements)
        ROLES.index_with do |role|
          empty_turns = board.empty_turns.fetch(role)
          placements.fetch(role) ? empty_turns : empty_turns + [ board.turn ]
        end
      end

      def conclude(board)
        rule = EMPTY_TURNS_THAT_LOSE.fetch(board.mode)
        absent = ROLES.select { rule.loses?(board.empty_turns.fetch(it), board.revealed_turns) }
        return finish(board, :absence, result_against(absent)) if absent.any?
        return frozen(board) if board.revealed_turns < TURNS

        finish(board, :points, leader(board.scores))
      end

      def seats?(roles) = roles.any? && roles.uniq.size == roles.size && (roles - ROLES).empty?

      def result_against(losers) = losers.one? ? other(losers.first) : :draw

      def leader(scores)
        return :draw if scores.fetch(:challenger) == scores.fetch(:opponent)

        scores.max_by(&:last).first
      end

      def finish(board, ending, result) = frozen(board.with(ending:, result:))

      def frozen(board) = Ractor.make_shareable(board)

      private_class_method :lanes_take?, :join, :strike, :share, :wear_down, :added_wear, :scored, :absences, :conclude, :seats?, :result_against, :leader, :finish, :frozen
    end
  end
end
