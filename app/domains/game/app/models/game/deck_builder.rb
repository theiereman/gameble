module Game
  # The best deck a collection can field for one game deck recipe of the lanes rules: pure, the same candidates give the same deck.
  module DeckBuilder
    Candidate = Data.define(:card_season_id, :card_id, :attack, :defence) do
      def cost = DuelRules.of_kind(:lanes).cost(attack, defence)
    end

    def self.budget = DuelRules.of_kind(:lanes).deck_budget

    def self.rules = DuelRules.of_kind(:lanes)

    def self.aim_of(recipe) = rules.game_deck_recipe(recipe)

    def self.price(card) = rules.cost(card.attack, card.defence)

    def self.fieldable?(candidates) = Deck::RECIPES.all? { size_for(it, candidates) }

    def self.call(recipe, candidates)
      aim = aim_of(recipe)
      games = fieldable_games(aim, candidates)
      size = size_for(recipe, candidates)
      return [] unless size

      best_picks(aim, games, size).map(&:card_season_id).sort
    end

    def self.size_for(recipe, candidates)
      aim = aim_of(recipe)
      games = fieldable_games(aim, candidates)
      cheapest = games.map { |editions| editions.map { price(it) }.min }.sort
      dearest = games.map { |editions| editions.map { price(it) }.max }.sort.reverse
      sizes = rules::DECK_SIZES
      enough = (aim.size..sizes.max).find { dearest.first(it).sum >= rules.deck_budget } || sizes.max
      (sizes.min..enough).select { cheapest.size >= it && cheapest.first(it).sum <= rules.deck_budget }.max
    end

    def self.fieldable_games(aim, candidates)
      candidates.select { aim.costs.cover?(price(it)) }.sort_by(&:card_season_id).group_by(&:card_id).values
    end
    private_class_method :fieldable_games

    # Group knapsack over (cards taken, cost), one edition per game: a state keeps its best picks, the earlier game wins a tie.
    def self.best_picks(aim, games, size)
      table = { [ 0, 0 ] => [ 0, [] ] }
      games.each do |editions|
        table.dup.each do |(count, cost), (total, picks)|
          next if count == size

          editions.each do |card|
            next if cost + price(card) > rules.deck_budget

            key = [ count + 1, cost + price(card) ]
            candidate = total + card.attack * aim.attack + card.defence * aim.defence
            table[key] = [ candidate, picks + [ card ] ] if table[key].nil? || candidate > table[key][0]
          end
        end
      end
      full = table.select { |(count, _), _| count == size }
      full.min_by { |(_, cost), (total, picks)| [ -total, -cost, picks.map(&:card_season_id) ] }&.last&.last || []
    end
    private_class_method :best_picks
  end
end
