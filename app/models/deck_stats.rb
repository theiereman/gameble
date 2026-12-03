# The deck editor's figures against the average card, for a deck seen from its list: a hit at ATK / (ATK + DEF), the
# damage ATK − DEF never below zero, the front's dodge at DEF / (ATK + DEF), the average DEF.
DeckStats = Data.define(:hit, :damage, :dodge, :defence) do
  def self.of(places, reference)
    places = places.map { it if it&.attack && it.defence }
    cards = places.compact
    front = places.first(Game::DuelRules::V2::FRONT_ROW).compact
    new(hit: average(cards) { it.attack.fdiv(it.attack + reference.defence) },
      damage: average(cards) { [ it.attack - reference.defence, 0 ].max },
      dodge: average(front) { it.defence.fdiv(reference.attack + it.defence) },
      defence: average(cards, &:defence))
  end

  def self.average(cards, &of) = cards.empty? ? 0.0 : cards.sum(&of).fdiv(cards.size)
end
