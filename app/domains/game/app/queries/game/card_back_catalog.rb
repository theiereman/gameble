module Game
  module CardBackCatalog
    def self.standard = CardBacks::STANDARD

    def self.find(key) = CardBacks.find(key)

    def self.for_achievement(achievement) = CardBacks.for_achievement(achievement)

    def self.active_key(player) = CardBacks.active_key(player)

    def self.active_with_season(player) = CardBacks.active_with_season(player)
  end
end
