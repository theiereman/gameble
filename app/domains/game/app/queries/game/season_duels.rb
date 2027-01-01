module Game
  # The season duel's figures, for the pages that state them and the screens that lay out its board.
  module SeasonDuels
    def self.in_force? = DuelRules.in_force::KIND == rules::KIND

    def self.season = rules::SEASON

    def self.starting_rating = ArenaRating::STARTING

    def self.deck_size = rules::DECK_SIZE

    def self.most_legendaries = rules::MOST_LEGENDARIES

    def self.slots = rules::SLOTS.size

    def self.goal = rules::GOAL

    def self.goal_step = rules::GOAL_STEP

    def self.turn_limit = rules::TURN_LIMIT

    def self.hand_limit = rules::HAND_LIMIT

    def self.starting_hand = rules::STARTING_HAND

    def self.energy = (rules::FIRST_ENERGY..rules::MOST_ENERGY)

    def self.families = rules::FAMILIES

    def self.rarities = rules::RARITIES

    def self.synergy(family) = rules::Families.synergy(family)

    def self.family_weight(rarity) = rules::Families.weight(rarity)

    def self.strikes_twice?(power) = rules::Powers.strikes_twice?(power)

    def self.slot_openings = rules::OPENS_ON_TURN

    def self.token(key) = rules::Tokens.card(key)

    def self.tokens = rules::Tokens.keys

    def self.rules = DuelRules.arena
    private_class_method :rules
  end
end
