module Game
  # The first duel a player learns on: both decks are drawn in a fixed order and the bot keeps to a script, under the season's
  # own rules. Each turn is a list of steps: something to read, a card to play, then the end of the turn.
  module GuidedDuel
    Step = Data.define(:key, :act, :spot, :side, :slot, :card, :beside, :foe) do
      def initialize(key:, act:, spot: nil, side: nil, slot: nil, card: nil, beside: nil, foe: nil) = super
    end

    SQUAD, DOOM, APEX, READY_OR_NOT, ION_FURY, COUNTER_STRIKE = 393380, 782330, 1172470, 1144200, 562860, 730
    DECK = [ SQUAD, DOOM, APEX, READY_OR_NOT, 594650, ION_FURY, 581320, COUNTER_STRIKE, 1237970, 1229490, 964800, 397540, 1328350, 359550, 2005010 ].freeze

    THYMESIA, TYRANNY, TOWER_OF_TIME, HELLPOINT, WASTELAND = 1343240, 362960, 617480, 628670, 719040
    BOT_DECK = [ THYMESIA, TYRANNY, 987840, TOWER_OF_TIME, HELLPOINT, WASTELAND, 1731070, 435150, 649950, 283640, 606880, 1374930, 957710, 421170, 1110910 ].freeze
    BOT_TURNS = [ {}, { THYMESIA => 2 }, { TYRANNY => 4 }, { WASTELAND => 2 }, { HELLPOINT => 1, TOWER_OF_TIME => 4 }, {} ].freeze

    def self.read(key, spot, **) = Step.new(key:, act: :read, spot:, **)

    def self.play(key, appid, slot, beside: nil)
      Step.new(key:, act: :play, spot: :slot, side: :mine, slot:, card: DECK.index(appid), beside: DECK.index(beside))
    end

    def self.close(key) = Step.new(key:, act: :end, spot: :end)
    private_class_method :read, :play, :close

    TURNS = [
      [ read(:goal, :track), play(:first_card, SQUAD, 2), close(:nothing_left) ],
      [ read(:unopposed, :track, card: DECK.index(SQUAD)), play(:linked, DOOM, 3, beside: SQUAD), close(:blind) ],
      [ read(:clash, :slot, side: :theirs, slot: 2, card: DECK.index(SQUAD), foe: BOT_DECK.index(THYMESIA)), play(:power, APEX, 1), close(:summons) ],
      [ read(:family, :family), read(:edge, :slot, side: :mine, slot: 3, card: DECK.index(DOOM), foe: BOT_DECK.index(TYRANNY)),
        play(:two_cards, READY_OR_NOT, 2), play(:own_edge, ION_FURY, 4), close(:close) ],
      [ play(:legendary, COUNTER_STRIKE, 2), read(:fatigue, :pile), close(:close) ],
      [ close(:win) ]
    ].freeze

    def self.cards = snapshot(DECK)

    def self.bot_cards = snapshot(BOT_DECK)

    def self.draw_order = (0...DuelRules.arena::DECK_SIZE).to_a

    # Nothing once the player has left the script: the bot plans for itself and the board explains no more.
    def self.steps(board) = followed?(board) ? TURNS.fetch(board.turn - 1, []) : []

    def self.bot_placements(board) = (scripted(:opponent, board.turn) if followed?(board) && board.turn <= TURNS.size)

    def self.followed?(board)
      board.turns.all? do |turn|
        turn.number <= TURNS.size && DuelRules.arena::ROLES.all? { (turn.placements.fetch(it) || []).to_set == scripted(it, turn.number).to_set }
      end
    end

    def self.scripted(role, turn)
      placement = DuelRules.arena::Placement
      return BOT_TURNS.fetch(turn - 1).map { |appid, slot| placement.new(card: BOT_DECK.index(appid), slot:) } if role == :opponent

      TURNS.fetch(turn - 1).select { it.act == :play }.map { placement.new(card: it.card, slot: it.slot) }
    end

    def self.snapshot(appids)
      card_ids = ArenaPool.call.to_h { [ it.appid, it.card_id ] }
      ArenaSnapshot.of(appids.map { ArenaPool::PoolCard.new(card_id: card_ids[it], entry: DuelRules.arena::Pool.of(it)) })
    end
    private_class_method :followed?, :scripted, :snapshot
  end
end
