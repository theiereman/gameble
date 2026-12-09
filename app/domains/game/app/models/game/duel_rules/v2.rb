module Game
  class DuelRules
    module V2
      VERSION = 2
      KIND = :shooting
      FIRST_LIFE = 22
      SECOND_LIFE = 21
      BUDGET = 90
      HAND = 4
      FRONT_ROW = 3
      MAX_PASSES = 3
      SEUM_POINTS = 20
      ROLES = %i[challenger opponent].freeze

      Card = Data.define(:attack, :defence)
      Played = Data.define(:hit, :damage, :riposte)
      Figures = Data.define(:card, :target, :chance, :damage, :riposte, :badges) do
        def chance_percent = (chance * 100).round
        def seum_chance_percent = ([ chance + Rational(SEUM_POINTS, 100), 1 ].min * 100).round
      end

      Shot = Data.define(:shooter, :card, :target, :roll, :seum) do
        def self.pass(shooter) = new(shooter:, card: nil, target: nil, roll: nil, seum: false)
        def pass? = card.nil?
      end

      State = Data.define(:cards, :remaining, :lives, :shooter, :passes, :ending, :winner, :last) do
        def over? = !ending.nil?
        def hand(role) = remaining.fetch(role).first(HAND)
        def front_row(role) = remaining.fetch(role).first(FRONT_ROW)
        def card(role, index) = cards.fetch(role).fetch(index)
      end

      class IllegalShot < StandardError
        attr_reader :code

        def initialize(code)
          @code = code
          super(code.to_s)
        end
      end

      module_function

      def other(role) = role == :challenger ? :opponent : :challenger

      def cost(attack, defence) = attack + defence

      def deck_budget = BUDGET

      def start(first_shooter:, challenger:, opponent:)
        cards = { challenger:, opponent: }
        State.new(cards:, remaining: cards.transform_values { (0...it.size).to_a },
          lives: { first_shooter => FIRST_LIFE, other(first_shooter) => SECOND_LIFE },
          shooter: first_shooter, passes: ROLES.index_with { 0 }, ending: nil, winner: nil, last: nil)
      end

      def replay(start_state, shots) = shots.reduce(start_state) { |state, shot| apply(state, shot) }

      def hit_range(attacker, defender) = 100 * (attacker.attack + defender.defence)

      def hit?(attacker, defender, roll, seum: false)
        roll < 100 * attacker.attack + (seum ? SEUM_POINTS * (attacker.attack + defender.defence) : 0)
      end

      def hit_damage(attacker, defender) = [ attacker.attack - defender.defence, 0 ].max
      def miss_riposte(attacker, defender) = [ defender.attack - attacker.defence, 0 ].max

      def lose(state, role, ending)
        raise IllegalShot, :duel_over if state.over?

        finish(state, ending, other(role))
      end

      def apply(state, shot)
        raise IllegalShot, :duel_over if state.over?
        raise IllegalShot, :not_your_move unless shot.shooter == state.shooter

        shot.pass? ? pass(state, shot.shooter) : shoot(state, shot)
      end

      def figures(state, role)
        foe = other(role)
        targets = state.remaining[foe].empty? ? [ nil ] : state.front_row(foe)
        state.hand(role).product(targets).map { |card, target| pair_figures(state, role, card, target) }
      end

      def pair_figures(state, role, card_index, target_index)
        card = state.card(role, card_index)
        foe = other(role)
        return exposed_figures(state, card, card_index, foe) if target_index.nil?

        target = state.card(foe, target_index)
        damage = hit_damage(card, target)
        riposte = miss_riposte(card, target)
        badges = []
        badges << :ko if damage.positive? && damage >= state.lives[foe]
        badges << :riposte_ko if riposte.positive? && riposte >= state.lives[role]
        Figures.new(card: card_index, target: target_index, chance: Rational(card.attack, card.attack + target.defence),
          damage:, riposte:, badges:)
      end

      def exposed_figures(state, card, card_index, foe)
        badges = [ :exposed ]
        badges << :ko if card.attack >= state.lives[foe]
        Figures.new(card: card_index, target: nil, chance: Rational(1), damage: card.attack, riposte: 0, badges:)
      end

      def pass(state, role)
        raise IllegalShot, :nothing_to_pass if state.hand(role).empty?

        passes = state.passes.merge(role => state.passes[role] + 1)
        state = state.with(passes:, last: nil)
        passes[role] >= MAX_PASSES ? lose(state, role, :absence) : hand_over(state)
      end

      def shoot(state, shot)
        role = shot.shooter
        foe = other(role)
        raise IllegalShot, :card_not_in_hand unless state.hand(role).include?(shot.card)

        played, destroyed = resolve(state, state.card(role, shot.card), shot, foe)
        remaining = state.remaining.merge(role => state.remaining[role] - [ shot.card ],
          foe => state.remaining[foe] - destroyed)
        lives = state.lives.merge(foe => state.lives[foe] - played.damage, role => state.lives[role] - played.riposte)
        conclude(state.with(remaining:, lives:, last: played), role)
      end

      def resolve(state, card, shot, foe)
        if state.remaining[foe].empty?
          raise IllegalShot, :target_not_in_front unless shot.target.nil?

          return [ Played.new(hit: true, damage: card.attack, riposte: 0), [] ]
        end
        raise IllegalShot, :target_not_in_front unless state.front_row(foe).include?(shot.target)

        target = state.card(foe, shot.target)
        raise IllegalShot, :bad_roll unless shot.roll.is_a?(Integer) && shot.roll.between?(0, hit_range(card, target) - 1)

        if hit?(card, target, shot.roll, seum: shot.seum)
          [ Played.new(hit: true, damage: hit_damage(card, target), riposte: 0), [ shot.target ] ]
        else
          [ Played.new(hit: false, damage: 0, riposte: miss_riposte(card, target)), [] ]
        end
      end

      def conclude(state, role)
        return finish(state, :ko, role) if state.lives[other(role)] <= 0
        return finish(state, :own_riposte_ko, other(role)) if state.lives[role] <= 0

        hand_over(state)
      end

      def hand_over(state)
        next_shooter = [ other(state.shooter), state.shooter ].find { state.remaining[it].any? }
        return state.with(shooter: next_shooter) if next_shooter

        lives = state.lives
        finish(state, :life, lives[:challenger] == lives[:opponent] ? :draw : lives.max_by { it.last }.first)
      end

      def finish(state, ending, winner) = state.with(ending:, winner:)

      private_class_method :pair_figures, :exposed_figures, :pass, :shoot, :resolve, :conclude, :hand_over, :finish
    end
  end
end
