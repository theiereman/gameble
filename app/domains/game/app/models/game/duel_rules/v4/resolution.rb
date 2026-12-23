module Game
  class DuelRules
    module V4
      # One revealed turn, worked on copies of the board's sides: the placed cards arrive, their powers fire (legendaries first),
      # the columns strike from left to right, each one's damage landing before the next, and both sides draw or tire.
      class Resolution
        Blow = Data.define(:role, :slot, :by, :amount)

        attr_reader :sides, :events, :gains, :stands

        def initialize(board, placements)
          @board = board
          @turn = board.turn
          @sides = copied(board.sides)
          @placements = placements
          @events = []
          @gains = ROLES.index_with { 0 }
          @stands = Stands.new
        end

        def copied(value)
          case value
          when Hash then value.transform_values { copied(it) }
          when Array then value.map { copied(it) }
          else value
          end
        end

        def run
          arrivals = place
          @stands.note(self)
          play_powers(arrivals)
          score_plans(counts_now)
          strike_by_column
          @stands.follow_strikes(self)
          turn_powers
          settle
          ROLES.each { @sides[it][:score] += @gains[it] }
          ROLES.each { draw_or_tire(it) }
          self
        end

        def card_of(role, unit) = @board.unit_card(role, unit)

        def standing(role, slot)
          unit = slots(role)[slot]
          return unless unit

          now = counts(role)
          left = defence_left(role, unit, now)
          { attack: attack(role, unit, now), defence: left, full: left + unit[:worn] }
        end

        def slots(role) = @sides.fetch(role)[:slots]

        def side(role) = @sides.fetch(role)

        def counts(role) = Families.counts(slots(role), ->(unit) { card_of(role, unit) })

        def counts_now = ROLES.index_with { counts(it) }

        def units_of(role, family, except: nil)
          slots(role).compact.select { !it.equal?(except) && card_of(role, it).family == family }
        end

        def gain(role, points)
          @gains[role] += points
        end

        def attack(role, unit, counts)
          card = card_of(role, unit)
          attack = card.attack + unit[:attack_bonus] + linked(role, unit)
          attack += Families.bonus(:fps, counts) if card.family == :fps
          attack += Families.bonus(:management, counts) * [ @turn - unit[:since], Families::MANAGEMENT_TURNS ].min if card.family == :management
          attack
        end

        def defence_left(role, unit, counts)
          card = card_of(role, unit)
          defence = card.defence + unit[:defence_bonus] + linked(role, unit)
          defence += Families.bonus(:rpg, counts) if card.family == :rpg
          defence - unit[:worn]
        end

        def linked(role, unit)
          card = card_of(role, unit)
          return 0 unless card.linked?

          slot = slots(role).index { it.equal?(unit) }
          return 0 unless slot

          [ slot - 1, slot + 1 ].count { SLOTS.cover?(it) && slots(role)[it] && card_of(role, slots(role)[it]).family == card.family }
        end

        def hurt(role, slot, amount, counts)
          unit = slots(role)[slot]
          return if unit.nil? || amount <= 0

          unit[:worn] += amount
          note(role, slot, :hit, amount, unit)
          fall(role, slot, counts) unless defence_left(role, unit, counts).positive?
        end

        def summon(role, slot, token, count, everywhere: false)
          spots = everywhere ? SLOTS.to_a : [ slot - 1, slot + 1 ]
          spots.select { SLOTS.cover?(it) && slots(role)[it].nil? && V4.open?(it, @turn) }.first(count).each do |spot|
            slots(role)[spot] = unit(token:)
            note(role, spot, :summon, nil, slots(role)[spot])
          end
        end

        def draw(role, count)
          count.times do
            break if side(role)[:deck].empty? || side(role)[:hand].size >= HAND_LIMIT

            side(role)[:hand] << side(role)[:deck].shift
          end
        end

        private

        def unit(card: nil, token: nil, attack_bonus: 0)
          { card:, token:, worn: 0, since: @turn, attack_bonus:, defence_bonus: 0, revived: 0 }
        end

        def note(role, slot, kind, amount, unit, by: nil)
          @events << Event.new(role:, slot:, kind:, amount:, card: unit[:token] || unit[:card], by:)
        end

        def place
          ROLES.flat_map do |role|
            @placements.fetch(role).map do |placement|
              side(role)[:hand].delete(placement.card)
              boost = side(role)[:boosts].delete(placement.card) || 0
              slots(role)[placement.slot] = unit(card: placement.card, attack_bonus: boost)
              [ role, placement.slot, slots(role)[placement.slot] ]
            end
          end
        end

        def play_powers(arrivals)
          ranked = arrivals.each_with_index.sort_by { |(role, _, unit), order| [ -RARITIES.index(card_of(role, unit).rarity), order ] }
          ranked.each do |(role, slot, unit), _|
            power = card_of(role, unit).power
            next unless power && slots(role)[slot].equal?(unit)

            noting_power(role, slot, unit, :power) { Powers.play(self, role, slot, unit, power) }
          end
        end

        # A power is noted (on arrival, or each turn as upkeep) before what it does, with the points it scored; what it does (hits, summons, cards drawn,
        # units boosted) points back at it.
        def noting_power(role, slot, unit, kind)
          gained = @gains[role]
          held = side(role)[:hand].size
          before = boosts
          at = @events.size
          yield
          settle
          drawn = side(role)[:hand].size - held
          @events << Event.new(role:, slot:, kind: :draw, amount: drawn, card: unit[:card]) if drawn.positive?
          boosted(before).each { |(of, at_slot, boosted_unit)| note(of, at_slot, :boost, nil, boosted_unit) }
          caused = @events.slice!(at..).map { it.with(cause: at) }
          @events.push(Event.new(role:, slot:, kind:, amount: @gains[role] - gained, card: unit[:card], cause: at), *caused)
          @stands.note(self, cause: at)
        end

        def boosts
          ROLES.flat_map do |role|
            slots(role).each_with_index.filter_map { |unit, slot| [ role, slot, unit, unit.values_at(:attack_bonus, :defence_bonus, :worn) ] if unit }
          end
        end

        def boosted(before)
          before.filter_map do |role, slot, unit, was|
            now = unit.values_at(:attack_bonus, :defence_bonus, :worn)
            gain_of = now[0] - was[0] + now[1] - was[1] - (now[2] - was[2])
            [ role, slot, unit ] if gain_of.positive? && slots(role)[slot].equal?(unit)
          end
        end

        # Every card strikes with the numbers it showed when the strikes began, unless an earlier column felled it; the cards
        # facing each other in a column strike at once.
        def strike_by_column
          counts = counts_now
          shown = ROLES.index_with { |role| SLOTS.map { standing(role, it) } }
          SLOTS.each do |slot|
            blows = ROLES.select { slots(it)[slot] }.flat_map { blows_of(it, slot, shown.fetch(it)[slot][:attack], counts.fetch(it)) }
            blows.select { it.amount.positive? }.each { land(it, shown, counts) }
          end
        end

        def blows_of(role, slot, attack, counts)
          card = card_of(role, slots(role)[slot])
          foe = V4.other(role)
          aim = V4.target(slot)
          aimed = Blow.new(role: foe, slot: aim, by: slot, amount: Powers.strikes_twice?(card.power) ? attack * 2 : attack)
          return [ aimed ] unless card.family == :arcade

          splashed = [ aim - 1, aim + 1 ].select { SLOTS.cover?(it) && !V4.edge?(it) && slots(foe)[it] }
          [ aimed, *splashed.map { aimed.with(slot: it, amount: Families.bonus(:arcade, counts)) } ]
        end

        # What a blow takes beyond a card's defence scores for the striker, as does all of it when no card stands there.
        def land(blow, shown, counts)
          role, slot = blow.role, blow.slot
          unit = slots(role)[slot]
          return score_strike(V4.other(role), blow) unless unit

          left = shown.fetch(role)[slot][:full] - unit[:worn]
          unit[:worn] += blow.amount
          note(role, slot, :hit, blow.amount, unit, by: blow.by)
          score_overflow(blow, blow.amount - left) if blow.amount > left
          fall(role, slot, counts.fetch(role), by: blow.by) if blow.amount >= left
        end

        def score_strike(role, blow)
          gain(role, blow.amount)
          @events << Event.new(role:, slot: blow.by, kind: :points, amount: blow.amount, card: nil)
        end

        def score_overflow(blow, points)
          gain(V4.other(blow.role), points)
          @events << Event.new(role: blow.role, slot: blow.slot, kind: :overflow, amount: points, card: nil, by: blow.by)
        end

        def score_plans(counts)
          ROLES.each do |role|
            planned = Families.bonus(:strategy, counts.fetch(role))
            next unless planned.positive?

            units_of(role, :strategy).each { |unit| score_bonus(role, slots(role).index { it.equal?(unit) }, planned, unit) }
          end
        end

        def score_bonus(role, slot, points, unit)
          gain(role, points)
          note(role, slot, :bonus, points, unit)
        end

        def turn_powers
          ROLES.each do |role|
            slots(role).each_with_index do |unit, slot|
              power = unit && card_of(role, unit).power
              next unless power && Powers.acts_each_turn?(power)

              noting_power(role, slot, unit, :upkeep) { Powers.each_turn(self, role, unit, power) }
            end
          end
        end

        def settle
          ROLES.each do |role|
            now = counts(role)
            SLOTS.each do |slot|
              unit = slots(role)[slot]
              fall(role, slot, now) if unit && !defence_left(role, unit, now).positive?
            end
          end
        end

        def fall(role, slot, counts, by: nil)
          unit = slots(role)[slot]
          card = card_of(role, unit)
          slots(role)[slot] = nil
          note(role, slot, :out, nil, unit, by:)
          return revive(role, slot, unit) if Powers.revives?(card.power) && unit[:revived].zero?
          return back_to_hand(role, unit, card) if Powers.returns_to_hand?(card.power) && returnable?(role, unit)
          return if card.token? || card.family != :survival

          back_under_deck(role, slot, unit, Families.bonus(:survival, counts))
        end

        def revive(role, slot, unit)
          slots(role)[slot] = unit.merge(worn: 0, revived: unit[:revived] + 1)
          note(role, slot, :revive, nil, unit)
        end

        def returnable?(role, unit) = !side(role)[:returned].include?(unit[:card]) && side(role)[:hand].size < HAND_LIMIT

        def back_to_hand(role, unit, card)
          side(role)[:returned] << unit[:card]
          side(role)[:hand] << unit[:card]
          side(role)[:boosts][unit[:card]] = side(role)[:boosts].fetch(unit[:card], 0) + Powers.return_boost(card.power)
        end

        def back_under_deck(role, slot, unit, points)
          return if points.zero? || side(role)[:recycled].include?(unit[:card])

          score_bonus(role, slot, points, unit)
          side(role)[:recycled] << unit[:card]
          side(role)[:deck] << unit[:card]
        end

        def draw_or_tire(role)
          return draw(role, 1) if side(role)[:deck].any?

          side(role)[:fatigue] += 1
          tired = side(role)[:fatigue]
          side(role)[:score] -= tired
          @events << Event.new(role:, slot: nil, kind: :fatigue, amount: tired, card: nil)
          wear_out(role, tired) unless slots(role).compact.any? { Powers.shields_from_fatigue?(card_of(role, it).power) }
        end

        def wear_out(role, tired)
          now = counts(role)
          SLOTS.each do |slot|
            unit = slots(role)[slot]
            next unless unit

            unit[:worn] += tired
            note(role, slot, :hit, tired, unit)
            next if defence_left(role, unit, now).positive?

            slots(role)[slot] = nil
            note(role, slot, :out, nil, unit)
          end
        end
      end
    end
  end
end
