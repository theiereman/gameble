module Game
  # The bot's placement of a turn, from what its own seat sees: it reveals every placement the rules allow with the
  # other side adding nothing, plays the turns left with no further card, and keeps the one that leads most. The cards
  # strike and wear in those turns too, so a card about to go out is worth little.
  class LanesPlanner
    LATER_TURNS_WEIGHT = 0.7

    def self.for(view, random: Random.new) = new(board: view.board, role: view.role, hand: view.mine.hand.map(&:index), random:)

    def initialize(board:, role:, hand:, rules: DuelRules.of_kind(:lanes), random: Random.new)
      @board = board
      @role = role
      @hand = hand
      @rules = rules
      @random = random
      @foe = rules.other(role)
    end

    def placements = allowed.max_by { [ worth(it), @random.rand ] }

    private

    def allowed
      card_sets.flat_map { lane_choices(it) }.reject { @rules.refusal(@board, @hand, @role, it) }
    end

    def card_sets
      sets = (0..@rules::MOST_CARDS_A_TURN).flat_map { @hand.combination(it).to_a }
      sets.select { |cards| cards.sum { @board.card(@role, it).cost } <= @board.budget }
    end

    def lane_choices(cards)
      @rules::LANES.to_a.repeated_permutation(cards.size).map do |lanes|
        cards.zip(lanes).map { |card, lane| @rules::Placement.new(card:, lane:) }
      end
    end

    def worth(placements)
      after = @rules.reveal(@board, @role => placements, @foe => [])
      lead(after) - lead(@board) + (LATER_TURNS_WEIGHT * (lead(played_out(after)) - lead(after)))
    end

    def played_out(board)
      board = @rules.reveal(board, challenger: [], opponent: []) until board.over?
      board
    end

    def lead(board) = board.scores.fetch(@role) - board.scores.fetch(@foe)
  end
end
