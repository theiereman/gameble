module Game
  module DuelDeckShapes
    Shape = Data.define(:size, :attack, :defence, :cost)
    Line = Data.define(:challenger, :opponent, :result)

    def self.call(rules_version)
      rules = DuelRules.for(rules_version)
      Duel.where(state: "finished", ending: "points", rules_version:).where.not(mode: "practice")
        .pluck(:challenger_cards, :opponent_cards, :result)
        .map { |challenger, opponent, result| Line.new(challenger: shape(challenger, rules), opponent: shape(opponent, rules), result:) }
    end

    def self.shape(cards, rules)
      values = cards.map { [ it.fetch("attack"), it.fetch("defence") ] }
      Shape.new(size: cards.size, attack: values.sum(&:first), defence: values.sum(&:last), cost: values.sum { rules.cost(*it) })
    end
    private_class_method :shape
  end
end
