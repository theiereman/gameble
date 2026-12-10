module Game
  module ShootingRules
    def self.version = rules::VERSION

    def self.front_row = rules::FRONT_ROW

    def self.max_passes = rules::MAX_PASSES

    def self.seum_points = rules::SEUM_POINTS

    def self.hit_damage(card, target) = rules.hit_damage(card, target)

    def self.miss_riposte(card, target) = rules.miss_riposte(card, target)

    def self.rules = DuelRules.shooting
    private_class_method :rules
  end
end
