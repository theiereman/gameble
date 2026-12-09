# The deck editor's figures against the average card, for a deck seen from its list: a hit at ATK / (ATK + DEF), the
# damage ATK − DEF never below zero weighed by that hit, the front's dodge at DEF / (ATK + DEF), the average DEF.
DeckStats = Data.define(:hit, :damage, :dodge, :defence) do
  def self.of(places, reference)
    places = places.map { it if it&.attack && it.defence }
    cards = places.compact
    front = places.first(Game::DuelRules.shooting::FRONT_ROW).compact
    hit = ->(card) { card.attack.fdiv(card.attack + reference.defence) }
    new(hit: average(cards, &hit),
      damage: average(cards) { hit.(it) * [ it.attack - reference.defence, 0 ].max },
      dodge: average(front) { it.defence.fdiv(reference.attack + it.defence) },
      defence: average(cards, &:defence))
  end

  def self.average(cards, &of) = cards.empty? ? 0.0 : cards.sum(&of).fdiv(cards.size)
end
