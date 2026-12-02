module DeckHoldingHelper
  def deck_holding_names(names) = t("decks.holding.names", decks: names.join(", "))

  def deck_holding_words(names) = t("decks.holding.words", decks: names.join(", "))
end
