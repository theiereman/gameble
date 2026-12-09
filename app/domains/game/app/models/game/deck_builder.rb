module Game
  # The best deck of 8 games a collection can field in the duel budget, for one recipe: pure, the same candidates give the same deck.
  module DeckBuilder
    Candidate = Data.define(:card_season_id, :card_id, :attack, :defence) do
      def cost = DuelRules.in_force.cost(attack, defence)
    end

    SCORES = {
      "stars" => ->(card) { [ card.attack, card.defence ] },
      "cults" => ->(card) { [ card.defence, card.attack ] },
      "balanced" => ->(card) { [ card.attack + card.defence, 0 ] }
    }.freeze

    SIZE = Deck::SLOTS.size
    SCALE = 100 # the second key weighs less than any step of the first

    def self.budget = DuelRules.in_force.deck_budget

    # True when a deck exists at all: 8 distinct games whose cheapest editions fit the budget together.
    def self.fieldable?(candidates)
      cheapest = candidates.group_by(&:card_id).values.map { |editions| editions.map(&:cost).min }
      cheapest.size >= SIZE && cheapest.sort.first(SIZE).sum <= budget
    end

    def self.call(recipe, candidates)
      score = SCORES.fetch(recipe.to_s)
      games = candidates.sort_by(&:card_season_id).group_by(&:card_id).values
      return [] if games.size < SIZE

      picks = best_picks(score, games)
      picks.map(&:card_season_id).sort
    end

    # Group knapsack over (cards taken, cost), one edition per game: a state keeps its heaviest picks, the earlier game wins a tie.
    def self.best_picks(score, games)
      room = budget
      table = { [ 0, 0 ] => [ 0, [] ] }
      games.each do |editions|
        previous = table.dup
        previous.each do |(count, cost), (total, picks)|
          next if count == SIZE

          editions.each do |card|
            next if cost + card.cost > room

            first, second = score.call(card)
            key = [ count + 1, cost + card.cost ]
            candidate = total + first * SCALE + second
            table[key] = [ candidate, picks + [ card ] ] if table[key].nil? || candidate > table[key][0]
          end
        end
      end
      full = table.select { |(count, _), _| count == SIZE }
      full.min_by { |(_, cost), (total, picks)| [ -total, cost, picks.map(&:card_season_id) ] }&.last&.last || []
    end
    private_class_method :best_picks
  end
end
