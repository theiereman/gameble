module Game
  module DeckLimits
    ATTACKS = 1..10
    DEFENCES = 1..5

    def self.value_ranges
      rules = DuelRules.in_force
      { "attack" => ATTACKS, "defence" => DEFENCES, "cost" => rules.cost(ATTACKS.begin, DEFENCES.begin)..rules.cost(ATTACKS.end, DEFENCES.end) }
    end

    def self.budget = DeckBuilder.budget

    def self.places = Deck::SLOTS.size

    def self.required = Deck::REQUIRED

    def self.first_turn_budget = DuelRules.in_force.turn_budget(1)
  end
end
