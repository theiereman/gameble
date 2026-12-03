module DeckEditorHelper
  StatBar = Data.define(:stat, :value, :tier, :trump)

  METRICS = %w[attack defence hit dodge damage riposte].freeze
  METRIC_SEGMENTS = 10
  RADAR_AXES = %w[attack defence hit front damage].freeze
  RADAR_RINGS = [ 0.25, 0.5, 0.75, 1 ].freeze
  RADAR_CENTRE = 160
  SPREADS = { attack: 1..10, defence: 1..5, cost: 2..15 }.freeze
  PIPS = 100

  def deck_editor_root_data(editor)
    deck = editor.deck
    { controller: "deck-editor", action: "keydown.esc->deck-editor#clear", deck_editor_deck_url_value: deck_path(token: deck.token), deck_editor_swap_url_value: deck_swap_path(token: deck.token),
      deck_editor_move_url_value: deck_move_path(token: deck.token), deck_editor_name_value: deck.name,
      deck_editor_budget_value: Game::DeckBuilder::BUDGET, deck_editor_reference_value: editor.averages.to_h.to_json,
      deck_editor_strings_value: screen_strings("decks.editor.strings") }
  end

  def deck_place_label(entry, position)
    entry ? t("decks.editor.strings.place_filled", card: entry.title, position:) : t("decks.editor.strings.place_empty", position:)
  end

  def deck_stat_tier(value) = (value / 10).clamp(0, 9)

  def deck_radar_points(level) = RADAR_AXES.each_index.map { deck_radar_point(it, level).join(",") }.join(" ")

  # The same geometry as radarPoint in the deck sheet script: axis 0 straight up, the others clockwise.
  def deck_radar_point(axis, level)
    angle = (-90 + 360.0 / RADAR_AXES.size * axis) * Math::PI / 180
    radius = 12 + 118 * level
    [ (RADAR_CENTRE + radius * Math.cos(angle)).round(1), (RADAR_CENTRE + radius * Math.sin(angle)).round(1) ]
  end
end
