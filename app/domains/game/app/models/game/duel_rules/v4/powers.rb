module Game
  class DuelRules
    module V4
      # What an epic or legendary card does beyond striking: on arrival, at every turn it stays in play, or when it falls.
      module Powers
        KEYS = %i[
          ace squad breach titan elden_lord companions second_life puppeteer cultural_victory expansion army overwatch
          horde remedy endurance anthill harvest colony roller_coaster infirmary escape death_loop dash duo
        ].freeze

        SUMMONS = {
          squad: [ :recruit, 2 ], titan: [ :titan, 1 ], companions: [ :companion, 2 ], army: [ :regiment, 2 ],
          anthill: [ :ant, 2 ], colony: [ :duplicant, 2 ], duo: [ :mugman, 1 ]
        }.freeze
        REVIVING = %i[elden_lord second_life].freeze
        RETURN_BOOSTS = { escape: 2, death_loop: 0 }.freeze
        CULTURE_POINTS = 8
        EXPANSION_DRAW = 2
        COASTER_POINTS = 2

        EACH_TURN = %i[cultural_victory harvest roller_coaster infirmary].freeze

        def self.acts_each_turn?(power) = EACH_TURN.include?(power)

        def self.revives?(power) = REVIVING.include?(power)

        def self.returns_to_hand?(power) = RETURN_BOOSTS.key?(power)

        def self.return_boost(power) = RETURN_BOOSTS.fetch(power)

        def self.strikes_twice?(power) = power == :dash

        # The nth card drawn from an empty deck costs n points, half as many when a power softens it.
        def self.fatigue_cost(times, powers) = powers.include?(:endurance) ? times.ceildiv(2) : times

        def self.play(turn, role, slot, unit, power)
          return turn.summon(role, slot, *SUMMONS.fetch(power)) if SUMMONS.key?(power)

          foe = V4.other(role)
          case power
          when :ace
            hurt_foes(turn, foe, 2, V4::SLOTS)
            turn.units_of(role, :fps).each { it[:attack_bonus] += 1 }
          when :breach then turn.hurt(foe, V4.target(slot), 3, turn.counts(foe))
          when :elden_lord
            turn.summon(role, slot, :ashen_spirit, 2)
            turn.units_of(role, :rpg).each { it.merge!(attack_bonus: it[:attack_bonus] + 1, defence_bonus: it[:defence_bonus] + 1) }
          when :puppeteer then turn.units_of(role, :rpg, except: unit).each { it[:defence_bonus] += 2 }
          when :cultural_victory then turn.gain(role, CULTURE_POINTS)
          when :expansion then turn.draw(role, EXPANSION_DRAW)
          when :overwatch then hurt_foes(turn, foe, 2, 1..3)
          when :horde then turn.summon(role, slot, :zombie, V4::SLOTS.size, everywhere: true)
          when :remedy then turn.units_of(role, :survival).each { it[:worn] = 0 }
          when :escape then escape(turn, foe, V4.target(slot))
          end
        end

        def self.each_turn(turn, role, unit, power)
          case power
          when :cultural_victory then turn.gain(role, turn.units_of(role, :strategy).size)
          when :harvest
            builders = turn.units_of(role, :management)
            builders.each { it[:attack_bonus] += 1 unless it.equal?(unit) }
            turn.gain(role, builders.size)
          when :roller_coaster then turn.gain(role, COASTER_POINTS)
          when :infirmary then turn.units_of(role, :management).each { it[:worn] = [ it[:worn] - 1, 0 ].max }
          end
        end

        def self.hurt_foes(turn, foe, amount, slots)
          slots.each { turn.hurt(foe, it, amount, turn.counts(foe)) if turn.slots(foe)[it] }
        end
        private_class_method :hurt_foes

        def self.escape(turn, foe, aim)
          [ aim - 1, aim, aim + 1 ].each do |slot|
            turn.hurt(foe, slot, 3, turn.counts(foe)) if V4::SLOTS.cover?(slot) && (slot == aim || !V4.edge?(slot))
          end
        end
        private_class_method :escape
      end
    end
  end
end
