module DeckEditorHelper
  StatBar = Data.define(:stat, :value, :tier, :trump)

  def deck_editor_root_data(editor)
    deck = editor.deck
    { controller: "deck-editor", action: "keydown.esc->deck-editor#clear", deck_editor_deck_url_value: deck_path(token: deck.token), deck_editor_swap_url_value: deck_swap_path(token: deck.token),
      deck_editor_move_url_value: deck_move_path(token: deck.token), deck_editor_name_value: deck.name,
      deck_editor_budget_value: Game::DeckBuilder::BUDGET, deck_editor_strings_value: screen_strings("decks.editor.strings") }
  end

  def deck_place_label(entry, position)
    entry ? t("decks.editor.strings.place_filled", card: entry.title, position:) : t("decks.editor.strings.place_empty", position:)
  end

  def deck_stat_tier(value) = (value / 10).clamp(0, 9)
end
