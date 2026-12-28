module Game
  class DuelRules
    module V4
      # A family's synergy: how many of its cards a side needs in play for each tier, and what each tier is worth.
      # A legendary counts twice; a summoned token counts once.
      module Families
        Synergy = Data.define(:family, :tiers, :values)

        SYNERGIES = {
          fps: Synergy.new(family: :fps, tiers: [ 3, 4, 5 ], values: [ 1, 2, 3 ]),
          rpg: Synergy.new(family: :rpg, tiers: [ 3, 4, 5 ], values: [ 1, 2, 3 ]),
          strategy: Synergy.new(family: :strategy, tiers: [ 2, 4 ], values: [ 6, 8 ]),
          survival: Synergy.new(family: :survival, tiers: [ 3, 5 ], values: [ 2, 18 ]),
          management: Synergy.new(family: :management, tiers: [ 3, 5 ], values: [ 2, 3 ]),
          arcade: Synergy.new(family: :arcade, tiers: [ 3, 5 ], values: [ 1, 2 ])
        }.freeze

        MANAGEMENT_TURNS = 3

        def self.synergy(family) = SYNERGIES.fetch(family)

        def self.weight(rarity) = rarity == :legendary ? 2 : 1

        def self.counts(board_slots, card_of)
          board_slots.compact.each_with_object(Hash.new(0)) do |unit, counts|
            card = card_of.call(unit)
            counts[card.family] += card.family_weight
          end
        end

        def self.tier(family, count) = synergy(family).tiers.count { count >= it }

        def self.bonus(family, counts)
          reached = tier(family, counts.fetch(family, 0))
          reached.zero? ? 0 : synergy(family).values.fetch(reached - 1)
        end
      end
    end
  end
end
