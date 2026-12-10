# A revealed turn the seat has not watched, as the board stood while it was played.
class LanesReplay
  Card = Data.define(:face, :placed, :after) do
    def worn? = after < face.defence

    def out? = after.zero?
  end

  Lane = Data.define(:number, :mine, :theirs, :mine_dealt, :theirs_dealt, :standing_before)
  Turn = Data.define(:number, :mine_score, :theirs_score, :pile_count, :drawn, :their_hand, :lanes)

  def self.unseen(view) = view.turns.select(&:unseen).reverse.map { turn_of(view, it) }

  def self.turn_of(view, turn)
    since = view.turns.select { it.number >= turn.number }
    Turn.new(number: turn.number,
      mine_score: view.mine.score - since.sum { it.lanes.sum(&:mine_dealt) },
      theirs_score: view.theirs.score - since.sum { it.lanes.sum(&:theirs_dealt) },
      pile_count: view.mine.pile_count + since.sum { it.drawn.size },
      drawn: turn.drawn, their_hand: turn.their_hand, lanes: lanes_of(turn))
  end

  def self.lanes_of(turn)
    mine, theirs = [ turn.mine, turn.theirs ].map { |placed| placed.to_a.map { it.card.index } }
    turn.lanes.zip(turn.standing_before).map do |strike, (mine_before, theirs_before)|
      Lane.new(number: strike.number, mine: cards(strike.mine_cards, mine), theirs: cards(strike.theirs_cards, theirs),
        mine_dealt: strike.mine_dealt, theirs_dealt: strike.theirs_dealt, standing_before: [ mine_before, theirs_before ])
    end
  end

  def self.cards(wears, placed) = wears.map { Card.new(face: it.card, placed: placed.include?(it.card.index), after: it.after) }

  private_class_method :turn_of, :lanes_of, :cards
end
