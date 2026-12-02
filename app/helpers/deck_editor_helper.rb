module DeckEditorHelper
  DECK_EDITOR_ACTIONS = {
    "deck-name" => { rename: :rename },
    "deck-slots" => { remove: :removeSlot },
    "deck-collection" => { choose: :choose, move: :move, sort: :sortBy, filter: :filterBy, more: :more, search: :search }
  }.freeze

  def deck_editor_root_data(editor)
    deck = editor.deck
    { controller: "deck-editor", action: screen_actions("deck-editor", DECK_EDITOR_ACTIONS),
      deck_editor_token_value: deck&.token.to_s, deck_editor_name_value: deck&.name.to_s,
      deck_editor_create_url_value: decks_path, deck_editor_deck_url_value: deck ? deck_path(token: deck.token) : "",
      deck_editor_strings_value: deck_editor_strings }
      .merge(screen_outlets("deck-editor", DECK_EDITOR_ACTIONS.keys))
  end

  def deck_entry_data(entry)
    { ref: entry.ref, game: entry.game, title: entry.title, availability: entry.availability, label: deck_entry_label(entry) }
  end

  def deck_collection_index(editor)
    kinds = {}
    cards = editor.entries.map do |entry|
      [ entry.ref, entry.title, kinds[[ deck_entry_tail(entry), entry.availability, "" ]] ||= kinds.size ]
    end
    { stats: [], kinds: kinds.keys, cards: }
  end

  def deck_stat_tier(value) = (value / 10).clamp(0, 9)

  StatBar = Data.define(:stat, :value, :tier, :trump)

  def deck_entry_label(entry) = "#{entry.title}, #{deck_entry_tail(entry)}"

  def deck_entry_tail(entry)
    @deck_entry_tails ||= {}
    @deck_entry_tails[[ entry.season_number, entry.availability ]] ||=
      [ SeasonMarkComponent.label(entry.season_number), deck_entry_detail(entry) ].compact_blank.join(", ")
  end

  def deck_entry_detail(entry)
    case entry.availability
    when :unranked then t("decks.editor.no_stats")
    when :reserved then t("trades.side.reserved", count: 1)
    end
  end

  def deck_slot_label(entry) = t("decks.editor.strings.remove_slot", card: entry&.title)

  private
    def deck_editor_strings
      screen_strings("decks.editor.strings").merge(
        notYetRanked: Game::AddCardToDeck.failure_message(:not_yet_ranked),
        noFreeCopy: Game::AddCardToDeck.failure_message(:no_free_copy))
    end
end
