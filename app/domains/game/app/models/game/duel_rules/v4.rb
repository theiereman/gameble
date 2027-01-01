module Game
  class DuelRules
    # The season duel: five slots a side that open over the first turns, a tug of war won the moment a lead reaches the goal,
    # families that grow stronger together, and a goal that comes closer every turn once both decks have run dry.
    module V4
      VERSION = 4
      KIND = :arena
      ROLES = %i[challenger opponent].freeze
      SLOTS = 0..4
      OPENS_ON_TURN = [ 3, 2, 1, 2, 3 ].freeze
      SEASON = 1
      GOAL = 100
      GOAL_STEP = 10
      DECK_SIZE = 15
      MOST_LEGENDARIES = 1
      STARTING_HAND = 4
      PILE = DECK_SIZE - STARTING_HAND
      HAND_LIMIT = 5
      FIRST_ENERGY = 2
      MOST_ENERGY = 8
      TURN_LIMIT = 30
      FAMILIES = %i[fps rpg strategy survival management arcade].freeze
      RARITIES = %i[common uncommon rare epic legendary].freeze

      EmptyTurnRule = V3::EmptyTurnRule
      EMPTY_TURNS_THAT_LOSE = V3::EMPTY_TURNS_THAT_LOSE
      ENDINGS = %i[points spent absence removed].freeze
      LOSING_ENDINGS = %i[absence removed].freeze
      REFUSALS = %i[card_not_in_hand slot_closed slot_taken over_energy].freeze

      Card = Data.define(:family, :rarity, :cost, :attack, :defence, :power) do
        def legendary? = rarity == :legendary
        def token? = rarity == :token
        def family_weight = Families.weight(rarity)
      end

      Placement = Data.define(:card, :slot)
      # cause: the power behind the event, by its place in the turn's events; by: the slot of the card whose strike dealt it.
      Event = Data.define(:role, :slot, :kind, :amount, :card, :cause, :by) do
        def initialize(role:, slot:, kind:, amount:, card:, cause: nil, by: nil) = super
      end
      # struck: how many columns had struck when the turn stopped, all of them unless the bar filled first. goal: the lead that wins from there on.
      Turn = Data.define(:number, :placements, :events, :gains, :stands, :struck, :goal)

      Board = Data.define(:mode, :cards, :sides, :empty_turns, :turns, :ending, :result, :goal) do
        def revealed_turns = turns.size
        def turn = revealed_turns + 1
        def over? = !ending.nil?
        def energy = V4.energy(turn)
        def side(role) = sides.fetch(role)
        def card(role, index) = cards.fetch(role).fetch(index)
        def hand(role) = side(role)[:hand]
        def deck(role) = side(role)[:deck]
        def slots(role) = side(role)[:slots]
        def scores = ROLES.index_with { side(it)[:score] }
        def lead(role) = scores.fetch(role) - scores.fetch(V4.other(role))
        def unit_card(role, unit) = unit[:token] ? Tokens.card(unit[:token]) : card(role, unit[:card])
        def placed(role) = turns.flat_map { (it.placements.fetch(role) || []).map(&:card) }
        def cards_out(role) = (placed(role).uniq - deck(role) - hand(role) - slots(role).compact.pluck(:card)).size
      end

      class DuelOver < StandardError
        def initialize(message = "the duel is over") = super
      end

      module_function

      def other(role) = role == :challenger ? :opponent : :challenger

      def energy(turn) = [ FIRST_ENERGY + turn - 1, MOST_ENERGY ].min

      def too_many_legendaries?(cards) = cards.count { it.rarity == :legendary } > MOST_LEGENDARIES

      def open?(slot, turn) = turn >= OPENS_ON_TURN.fetch(slot)

      def target(slot) = { SLOTS.first => SLOTS.first + 1, SLOTS.last => SLOTS.last - 1 }.fetch(slot, slot)

      def edge?(slot) = slot == SLOTS.first || slot == SLOTS.last

      def start(mode:, challenger:, opponent:, decks:, pile: PILE)
        raise ArgumentError, "no duel is played in mode #{mode.inspect}" unless EMPTY_TURNS_THAT_LOSE.key?(mode)

        cards = { challenger: challenger.dup, opponent: opponent.dup }
        cards.each_value { raise ArgumentError, "a deck holds #{DECK_SIZE} cards, not #{it.size}" unless it.size == DECK_SIZE }
        sides = ROLES.index_with { |role| new_side(decks.fetch(role), pile) }
        frozen(Board.new(mode:, cards:, sides:, empty_turns: ROLES.index_with { [] }, turns: [], ending: nil, result: nil, goal: GOAL))
      end

      def new_side(order, pile)
        raise ArgumentError, "a deck order holds each of #{DECK_SIZE} cards once" unless order.sort == (0...DECK_SIZE).to_a

        { deck: order.drop(STARTING_HAND).first(pile), hand: order.first(STARTING_HAND), slots: SLOTS.map { nil }, score: 0,
          returned: [], recycled: [], boosts: {} }
      end

      def hand(board, role) = board.hand(role)

      def free_slots(board, role) = SLOTS.select { open?(it, board.turn) && board.slots(role)[it].nil? }

      def refusal(board, role, placements)
        raise DuelOver if board.over?

        cards = placements.map(&:card)
        slots = placements.map(&:slot)
        return :card_not_in_hand unless cards.uniq.size == cards.size && (cards - board.hand(role)).empty?
        return :slot_closed unless slots.all? { SLOTS.cover?(it) && open?(it, board.turn) }
        return :slot_taken unless slots.uniq.size == slots.size && slots.all? { board.slots(role)[it].nil? }

        :over_energy if cards.sum { board.card(role, it).cost } > board.energy
      end

      def reveal(board, challenger:, opponent:)
        raise DuelOver if board.over?

        placements = { challenger: challenger&.dup, opponent: opponent&.dup }
        resolution = Resolution.new(board, placements.transform_values { it || [] })
        resolution.run
        turn = Turn.new(number: board.turn, placements:, events: resolution.events, gains: resolution.gains,
          stands: resolution.stands, struck: resolution.struck, goal: goal_after(board, resolution.sides))
        conclude(board.with(sides: resolution.sides, goal: turn.goal, empty_turns: absences(board, placements), turns: board.turns + [ turn ]))
      end

      # Once both decks are empty the lead that wins shrinks at the end of every turn.
      def goal_after(board, sides)
        decided = board.with(sides:).lead(:challenger).abs >= board.goal
        return board.goal if decided || sides.values.any? { it[:deck].any? }

        [ board.goal - GOAL_STEP, GOAL_STEP ].max
      end

      def standing(board, role) = Resolution.new(board, {}).then { |at| SLOTS.map { at.standing(role, it) } }

      # A duel played before a change to these rules may now end sooner than it did.
      def replay(board, turns) = turns.reduce(board) { |played, turn| played.over? ? played : reveal(played, **turn) }

      def lose(board, roles, ending)
        losers = Array(roles)
        raise DuelOver if board.over?
        raise ArgumentError, "a duel is lost by #{LOSING_ENDINGS.join(' or ')}, not #{ending.inspect}" unless LOSING_ENDINGS.include?(ending)
        raise ArgumentError, "a duel is lost by one or both of #{ROLES}, not #{roles.inspect}" unless seats?(losers)

        finish(board, ending, result_against(losers))
      end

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
        return finish(board, :points, leader(board)) if board.lead(:challenger).abs >= board.goal
        return finish(board, :spent, leader(board)) if spent?(board) || board.revealed_turns >= TURN_LIMIT

        out_of_cards?(board) ? played_out(board) : frozen(board)
      end

      def spent?(board) = out_of_cards?(board) && ROLES.all? { board.slots(it).none? }

      def out_of_cards?(board) = ROLES.all? { board.deck(it).empty? && board.hand(it).empty? }

      # Nobody has a choice left: the duel ends at once on the score the turns to come lead to, unless one gives a card back.
      def played_out(board)
        later = reveal(board, challenger: [], opponent: [])
        return frozen(board) unless later.over?

        sides = ROLES.index_with { board.side(it).merge(score: later.scores.fetch(it)) }
        finish(board.with(sides:, goal: later.goal), later.ending, later.result)
      end

      def leader(board)
        lead = board.lead(:challenger)
        return :draw if lead.zero?

        lead.positive? ? :challenger : :opponent
      end

      def seats?(roles) = roles.any? && roles.uniq.size == roles.size && (roles - ROLES).empty?

      def result_against(losers) = losers.one? ? other(losers.first) : :draw

      def finish(board, ending, result) = frozen(board.with(ending:, result:))

      def frozen(board) = Ractor.make_shareable(board)

      private_class_method :new_side, :goal_after, :absences, :conclude, :spent?, :out_of_cards?, :played_out, :leader, :seats?, :result_against, :finish, :frozen
    end
  end
end
