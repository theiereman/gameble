module Game
  class DuelRules
    module V4
      # The numbers every card shows while a turn plays: as it stood once the placed cards had landed (or when it was
      # summoned), then how each power shifted them. Strikes are left out: their hits say what they take.
      class Stands
        Stand = Data.define(:attack, :defence, :full, :shifts)
        Shift = Data.define(:cause, :attack, :defence, :full)
        GONE = { attack: 0, defence: 0, full: 0 }.freeze

        def initialize
          @stands = ROLES.index_with { SLOTS.map { nil } }
          @last = {}
        end

        def of(role) = @stands.fetch(role)

        def note(resolution, cause: nil)
          ROLES.product(SLOTS.to_a) do |role, slot|
            unit = resolution.slots(role)[slot]
            unit ? follow(role, slot, unit.values_at(:card, :token), resolution.standing(role, slot), cause) : lose(role, slot, cause)
          end
        end

        # What the strikes changed is told by their hits, so the powers that follow shift the numbers from here.
        def follow_strikes(resolution)
          @last.each_key do |role, slot|
            unit = resolution.slots(role)[slot]
            @last[[ role, slot ]] = unit && [ unit.values_at(:card, :token), resolution.standing(role, slot) ]
          end
          @last.compact!
        end

        private

        def follow(role, slot, name, now, cause)
          known, before = @last[[ role, slot ]]
          if known == name
            shift(role, slot, now.to_h { |number, value| [ number, value - before[number] ] }, cause)
          else
            @stands[role][slot] = Stand.new(**now, shifts: [])
          end
          @last[[ role, slot ]] = [ name, now ]
        end

        def lose(role, slot, cause)
          _, before = @last.delete([ role, slot ])
          shift(role, slot, GONE.merge(defence: -before[:defence]), cause) if before
        end

        def shift(role, slot, change, cause)
          @stands[role][slot].shifts << Shift.new(cause:, **change) if change.values.any?(&:nonzero?)
        end
      end
    end
  end
end
