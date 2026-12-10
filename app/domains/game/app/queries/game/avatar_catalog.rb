module Game
  module AvatarCatalog
    def self.default = Avatars.default

    def self.for_achievement(achievement) = Avatars.for_achievement(achievement)
  end
end
