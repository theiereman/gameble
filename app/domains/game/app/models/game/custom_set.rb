module Game
  class CustomSet < ApplicationRecord
    self.table_name = "game_custom_sets"

    CUSTOM = "custom"
    STEAM_LIBRARY = "steam_library"

    has_secure_token :token, length: 24

    has_many :games, class_name: "Game::CustomSetGame", inverse_of: :custom_set
    has_many :follows, class_name: "Game::CustomSetFollow", inverse_of: :custom_set

    enum :kind, { custom: CUSTOM, steam_library: STEAM_LIBRARY }, validate: true

    scope :shared, -> { custom.where.not(shared_at: nil) }

    def name_refused? = !refused_name.nil? && !name.nil? && name.casecmp?(refused_name)

    def self.named(name)
      where("lower(name) = lower(?)", name)
    end
  end
end
