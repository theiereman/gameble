module Game
  # The figures of the lanes duel the game applies, for the pages that state them.
  module LanesRules
    def self.turns = rules::TURNS

    def self.lanes = rules::LANES.size

    def self.deck_sizes = rules::DECK_SIZES

    def self.deck_budget = rules.deck_budget

    def self.defence_prices = rules::DEFENCE_PRICES

    def self.defence_weight = rules::DEFENCE_WEIGHT

    def self.play_defence(printed) = printed && printed * defence_weight

    def self.hand_size = rules::HAND

    def self.turn_budgets = rules::TURN_BUDGETS

    def self.most_cards_a_turn = rules::MOST_CARDS_A_TURN

    def self.cards_a_lane = rules::LANE_PLACES

    def self.empty_turns_to_lose(mode) = rules::EMPTY_TURNS_THAT_LOSE.fetch(mode).count

    def self.live_turn = DuelClock::TURN

    def self.absence = DuelClock::ABSENCE

    def self.deferred_turn_days = DuelClock::DEFERRED_TURN_DAYS.to_a

    def self.rules = DuelRules.of_kind(:lanes)
    private_class_method :rules
  end
end
