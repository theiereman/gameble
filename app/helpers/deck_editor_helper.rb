module DeckEditorHelper
  StatBar = Data.define(:stat, :value, :tier, :trump)

  SPREADS = { attack: 1..10, defence: 1..5, cost: 2..16 }.freeze

  def deck_editor_root_data(editor, unsaved:)
    { controller: "deck-editor", action: "keydown.esc->deck-editor#clear click@document->deck-editor#outside",
      deck_editor_rules_value: deck_editor_rules.to_json,
      deck_editor_strings_value: screen_strings("decks.editor.strings"), deck_editor_unsaved_value: unsaved }
  end

  def deck_editor_rules
    { budget: Game::DeckBuilder.budget, places: Game::Deck::SLOTS.size, required: Game::Deck::REQUIRED,
      turnBudget: Game::DuelRules.in_force.turn_budget(1) }
  end

  def deck_credits_figure(editor)
    figure = safe_join([ tag.b(editor.cost, data: { sheet: "spent" }), " / #{Game::DeckBuilder.budget}" ])
    t("decks.editor.budget_html", figure:)
  end

  def deck_stat_tier(value) = (value / 10).clamp(0, 9)

  def deck_place_requirement(position) = position > Game::Deck::REQUIRED ? "optional" : "required"

  def deck_place_label(entry, position)
    return t("decks.editor.strings.place_filled", card: entry.title, cost: entry.cost) if entry

    t("decks.editor.strings.place_empty_#{position > Game::Deck::REQUIRED ? "optional" : "required"}")
  end
end
