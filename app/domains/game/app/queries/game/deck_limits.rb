module Game
  module DeckLimits
    ATTACKS = 1..10
    DEFENCES = 1..5

    def self.value_ranges
      rules = DuelRules.of_kind(:lanes)
      { "attack" => ATTACKS, "defence" => LanesRules.play_defence(DEFENCES.begin)..LanesRules.play_defence(DEFENCES.end), "cost" => rules.cost(ATTACKS.begin, DEFENCES.begin)..rules.cost(ATTACKS.end, DEFENCES.end) }
    end

    def self.value_step(stat) = stat == "defence" ? LanesRules.defence_weight : 1

    def self.budget = DeckBuilder.budget

    def self.places = Deck::SLOTS.size

    def self.required = Deck::REQUIRED

    def self.first_turn_budget = DuelRules.of_kind(:lanes).turn_budget(1)
  end
end
