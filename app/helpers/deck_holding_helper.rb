module DeckHoldingHelper
  def deck_holding_names(tag) = deck_holding_sentences(tag, "decks.holding.names", "decks.holding.hole")

  def deck_holding_words(tag) = deck_holding_sentences(tag, "decks.holding.words", "decks.holding.hole_words")

  private
    def deck_holding_sentences(tag, names_key, hole_key)
      [ t(names_key, decks: tag.names.join(", ")), (t(hole_key, decks: tag.holes.join(", ")) if tag.hole?) ].compact.join(" · ")
    end
end
