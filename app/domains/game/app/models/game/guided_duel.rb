module Game
  # The first duel a player learns on, under the season's own rules. Its first turns are scripted, a step at a time; then the
  # player finishes the duel alone, and what they had not met yet is explained once it has happened. Both decks are drawn in
  # a fixed order from a short pile, so that fatigue comes early.
  module GuidedDuel
    Step = Data.define(:key, :act, :spot, :side, :slot, :card, :foe) do
      def initialize(key:, act:, spot: nil, side: nil, slot: nil, card: nil, foe: nil) = super
    end

    SQUAD, DOOM, APEX, READY_OR_NOT, ION_FURY, COUNTER_STRIKE = 393380, 782330, 1172470, 1144200, 562860, 730
    DECK = [ SQUAD, DOOM, APEX, READY_OR_NOT, ION_FURY, COUNTER_STRIKE, 594650, 581320, 1237970, 1229490, 964800, 397540, 1328350, 359550, 2005010 ].freeze

    THYMESIA, TYRANNY = 1343240, 362960
    BOT_DECK = [ THYMESIA, TYRANNY, 987840, 617480, 628670, 719040, 1731070, 435150, 649950, 283640, 606880, 1374930, 957710, 421170, 1110910 ].freeze
    PILE = 3

    def self.read(key, spot, **) = Step.new(key:, act: :read, spot:, **)

    def self.play(key, appid, slot) = Step.new(key:, act: :play, spot: :slot, side: :mine, slot:, card: DECK.index(appid))

    def self.close(key) = Step.new(key:, act: :end, spot: :end)
    private_class_method :read, :play, :close

    SCRIPT = [
      [ read(:goal, :track), play(:first_card, SQUAD, 2), close(:nothing_left) ],
      [ read(:unopposed, :track, card: DECK.index(SQUAD)), play(:neighbour, DOOM, 3), close(:blind) ],
      [ read(:clash, :slot, side: :theirs, slot: 2, card: DECK.index(SQUAD), foe: BOT_DECK.index(THYMESIA)), play(:power, APEX, 1), close(:summons) ]
    ].freeze
    BOT_SCRIPT = [ {}, { THYMESIA => 2 }, { TYRANNY => 4 } ].freeze
    HANDOVER = [ read(:family, :family), read(:your_turn, :hand) ].freeze
    DISCOVERIES = %i[fatigue legendary edge].freeze

    def self.cards = snapshot(DECK)

    def self.bot_cards = snapshot(BOT_DECK)

    def self.draw_order = (0...DuelRules.arena::DECK_SIZE).to_a

    # Nothing once the player has left the script: the bot plans for itself and the board explains no more.
    def self.steps(board)
      return [] unless followed?(board)
      return SCRIPT.fetch(board.turn - 1) if scripted?(board.turn)

      board.revealed_turns == SCRIPT.size ? HANDOVER : [ discoveries(board).last ].compact
    end

    def self.bot_placements(board) = (scripted(:opponent, board.turn) if scripted?(board.turn) && followed?(board))

    def self.scripted?(turn) = turn <= SCRIPT.size

    def self.followed?(board)
      board.turns.first(SCRIPT.size).all? do |turn|
        DuelRules.arena::ROLES.all? { (turn.placements.fetch(it) || []).to_set == scripted(it, turn.number).to_set }
      end
    end

    def self.scripted(role, turn)
      placement = DuelRules.arena::Placement
      return BOT_SCRIPT.fetch(turn - 1).map { |appid, slot| placement.new(card: BOT_DECK.index(appid), slot:) } if role == :opponent

      SCRIPT.fetch(turn - 1).select { it.act == :play }.map { placement.new(card: it.card, slot: it.slot) }
    end

    # What the board explains after each turn the player played alone: one thing at most, the others keep for a later turn.
    def self.discoveries(board)
      alone = board.turns.drop(SCRIPT.size)
      alone.each_index.with_object([]) do |last, found|
        latest_first = alone.first(last + 1).reverse.flat_map(&:events)
        unexplained = DISCOVERIES - found.compact.map(&:key)
        found << unexplained.filter_map { discovery(it, latest_first) }.first
      end
    end

    def self.discovery(key, events)
      case key
      when :fatigue then read(:fatigue, :pile) if events.any? { it.kind == :fatigue && it.role == :challenger }
      when :legendary
        fired = events.find { it.kind == :power && it.role == :challenger && it.card == DECK.index(COUNTER_STRIKE) }
        read(:legendary, :slot, side: :mine, slot: fired.slot, card: fired.card) if fired
      when :edge
        hit = events.find { it.kind == :hit && it.by && DuelRules.arena.edge?(it.by) }
        read(:edge, :slot, side: hit.role == :challenger ? :mine : :theirs, slot: hit.slot) if hit
      end
    end

    def self.snapshot(appids)
      card_ids = ArenaPool.call.to_h { [ it.appid, it.card_id ] }
      ArenaSnapshot.of(appids.map { ArenaPool::PoolCard.new(card_id: card_ids[it], entry: DuelRules.arena::Pool.of(it)) })
    end
    private_class_method :scripted?, :followed?, :scripted, :discoveries, :discovery, :snapshot
  end
end
