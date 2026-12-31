module Game
  class DuelRules
    module V4
      # The units a power summons: they fight and count for their family, and vanish when they fall.
      module Tokens
        CARDS = {
          recruit: Card.new(family: :fps, rarity: :token, cost: 0, attack: 1, defence: 1, power: nil),
          titan: Card.new(family: :fps, rarity: :token, cost: 0, attack: 3, defence: 3, power: nil),
          companion: Card.new(family: :rpg, rarity: :token, cost: 0, attack: 1, defence: 3, power: nil),
          ashen_spirit: Card.new(family: :rpg, rarity: :token, cost: 0, attack: 2, defence: 3, power: nil),
          regiment: Card.new(family: :strategy, rarity: :token, cost: 0, attack: 2, defence: 2, power: nil),
          ant: Card.new(family: :survival, rarity: :token, cost: 0, attack: 1, defence: 2, power: nil),
          zombie: Card.new(family: :survival, rarity: :token, cost: 0, attack: 2, defence: 1, power: nil),
          duplicant: Card.new(family: :management, rarity: :token, cost: 0, attack: 1, defence: 2, power: nil),
          mugman: Card.new(family: :arcade, rarity: :token, cost: 0, attack: 2, defence: 2, power: nil)
        }.freeze

        def self.card(key) = CARDS.fetch(key.to_sym)

        def self.keys = CARDS.keys
      end
    end
  end
end
