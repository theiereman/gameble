module Game
  module DeckLimits
    def self.budget = DeckBuilder.budget

    def self.places = Deck::SLOTS.size

    def self.required = Deck::REQUIRED

    def self.first_turn_budget = DuelRules.in_force.turn_budget(1)
  end
end
