module DeckEditorHelper
  StatBar = Data.define(:stat, :value, :tier, :trump)

  METRICS = %w[hit damage dodge riposte].freeze
  RADAR_AXES = %w[hit damage dodge defence].freeze
  RADAR_RINGS = [ 0.25, 0.5, 0.75, 1 ].freeze
  RADAR_CENTRE = [ 192, 144 ].freeze
  RADAR_LABEL_LEVEL = 1.1
  SPREADS = { attack: 1..10, defence: 1..5, cost: 2..15 }.freeze
  MAX_COST = SPREADS[:cost].last
  SKELETONS = 8
  ZONES = %w[front support reserve].freeze
  UNDO_ICON = Rails.root.join("app/frontend/images/lucide/undo-2.svg").read.strip.freeze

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

  def deck_completion(count)
    count < Game::Deck::SLOTS.size ? t("decks.editor.strings.incomplete", count:) : t("decks.editor.strings.complete", count:)
  end

  def undo_icon
    attributes = tag.attributes(class: "deck-formation__undo-icon", aria: { hidden: true }, focusable: false)
    UNDO_ICON.sub("<svg ", "<svg #{attributes} ").html_safe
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
