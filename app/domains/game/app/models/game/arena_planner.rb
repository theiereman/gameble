module Game
  # The bot's placement of a season duel turn, from what its own seat sees: it reveals each placement it can afford with the
  # other side adding nothing and keeps the one that leaves it furthest ahead, counting the cards still standing.
  class ArenaPlanner
    MOST_TRIES_PER_SET = 60
    STANDING_WEIGHT = 0.6
    CARD_WEIGHT = 0.1

    def initialize(board:, role:, rules: DuelRules.of_kind(:arena), random: Random.new)
      @board = board
      @role = role
      @rules = rules
      @random = random
      @foe = rules.other(role)
    end

    def placements
      options = card_sets.flat_map { slot_choices(it) }
      options.max_by { [ worth(it), @random.rand ] } || []
    end

    private

    def free = @rules.free_slots(@board, @role)

    def card_sets
      hand = @board.hand(@role)
      (0..[ hand.size, free.size ].min).flat_map { hand.combination(it).to_a }
        .select { |cards| cards.sum { @board.card(@role, it).cost } <= @board.energy }
    end

    def slot_choices(cards)
      orders = free.permutation(cards.size).to_a
      orders = orders.sample(MOST_TRIES_PER_SET, random: @random) if orders.size > MOST_TRIES_PER_SET
      orders.map { |slots| cards.zip(slots).map { |card, slot| @rules::Placement.new(card:, slot:) } }
    end

    def worth(placements)
      after = @rules.reveal(@board, @role => placements, @foe => [])
      (won?(after) ? @rules::GOAL : 0) + after.lead(@role) + (STANDING_WEIGHT * (standing(after, @role) - standing(after, @foe))) + (CARD_WEIGHT * placements.size)
    end

    def won?(board) = board.over? && board.result == @role

    def standing(board, role)
      board.slots(role).compact.sum do |unit|
        card = board.unit_card(role, unit)
        card.attack + [ card.defence - unit[:worn], 0 ].max
      end
    end
  end
end
