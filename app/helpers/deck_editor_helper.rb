module DeckEditorHelper
  StatBar = Data.define(:stat, :value, :tier, :trump)

  METRICS = %w[hit damage dodge riposte].freeze
  RADAR_AXES = %w[hit damage dodge defence].freeze
  RADAR_RINGS = [ 0.25, 0.5, 0.75, 1 ].freeze
  RADAR_CENTRE = [ 192, 144 ].freeze
  RADAR_LABEL_LEVEL = 1.1
  SPREADS = { attack: 1..10, defence: 1..5, cost: 2..16 }.freeze
  ZONES = %w[front support reserve].freeze

  def deck_editor_root_data(editor, unsaved:)
    { controller: "deck-editor", action: "keydown.esc->deck-editor#clear click@document->deck-editor#outside",
      deck_editor_budget_value: Game::DeckBuilder.budget, deck_editor_reference_value: deck_editor_reference(editor).to_json,
      deck_editor_strings_value: screen_strings("decks.editor.strings"), deck_editor_unsaved_value: unsaved }
  end

  def deck_editor_reference(editor)
    averages = editor.averages
    average_cost = Game::DuelRules.in_force.cost(averages.attack.round, averages.defence.round.clamp(1, 5))
    averages.to_h.merge(cost: average_cost)
  end

  def deck_credits_figure(editor)
    figure = safe_join([ tag.b(editor.cost, data: { sheet: "spent" }), " / #{Game::DeckBuilder.budget}" ])
    t("duels.decks.credits_html", figure:)
  end

  def deck_place_label(entry, position)
    entry ? t("decks.editor.strings.place_filled", card: entry.title, position:) : t("decks.editor.strings.place_empty", position:)
  end

  def deck_stat_tier(value) = (value / 10).clamp(0, 9)

  def deck_radar_points(level) = RADAR_AXES.each_index.map { deck_radar_point(it, level).join(",") }.join(" ")

  # The same geometry as radarPoints in the deck sheet script: axis 0 straight up, the others clockwise.
  def deck_radar_point(axis, level)
    angle = (-90 + 360.0 / RADAR_AXES.size * axis) * Math::PI / 180
    radius = 8 + 94 * level
    centre_x, centre_y = RADAR_CENTRE
    [ (centre_x + radius * Math.cos(angle)).round(1), (centre_y + radius * Math.sin(angle)).round(1) ]
  end

  # Where an axis's name and figure start, two lines set just past the outer ring: above it, beside it or below it.
  def deck_radar_label(axis)
    x, y = deck_radar_point(axis, RADAR_LABEL_LEVEL)
    case axis
    when 0 then [ x, y - 21, "middle" ]
    when 1 then [ x, y - 4, "start" ]
    when 2 then [ x, y + 11, "middle" ]
    else [ x, y - 4, "end" ]
    end
  end
end
