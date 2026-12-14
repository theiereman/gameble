module TradesHelper
  COUNTER_FORM_ID = "trade-counter-form"
  DRAFT_FORM_ID = "trade-draft-form"
  BOARD_FRAME = "trade-board-frame"
  FACES_PER_REQUEST = 36
  CARD_KEY = /\A(.+)--s(\d{1,9})\z/
  PICKER_CHIPS = { friend: %w[duplicates missing shared], own: %w[duplicates missing available] }.freeze
  BOARD_CHILDREN = %w[trade-board-send].freeze
  PICK_ROW = %i[key title rarity genre goals owned reserved max copies other_copies label tag available price decks].freeze
  BOARD_ACTIONS = {
    "trade-board-side" => { add: :openPicker, remove: :removeLine, quantity: :setLineQuantity },
    "trade-board-picker" => { toggle: :togglePick, quantity: :setPickQuantity, filter: :setFilter,
                              clear: :clearFilters, more: :showMore, move: :moveActive, place: :place, close: :closePicker }
  }.freeze

  BoardPick = Data.define(:key, :view, :owned, :reserved, :max, :copies, :other_copies, :price, :decks) do
    def unavailable? = max < 1
    def decked? = decks.decked?
  end
  BoardLine = Data.define(:pick, :quantity) do
    def key = pick.key
    def view = pick.view
    def max = pick.max
    def price = pick.price
  end

  def trades_refusal(friend)
    if !Game::ProfileAccess.open_to_friends?(current_player) then :own_profile_private
    elsif !Game::ProfileAccess.open_to_friends?(friend) then :friend_profile_private
    end
  end

  def trades_closed_line(refusal, friend)
    text = Game::Operation.failure_message(refusal, name: friend_name(friend))
    settings = link_to(t("trades.closed.settings"), settings_path, class: "trades-closed__link") if refusal == :own_profile_private
    tag.p(safe_join([ text, settings ].compact, " "), class: "trades-closed")
  end

  def trade_groups(trades)
    { yours: trades.yours, theirs: trades.theirs, recent: trades.recent }
  end

  def trade_line_title(line, cards)
    view = cards[line.card_season_id] or return
    line.quantity > 1 ? "#{view.title} ×#{line.quantity}" : view.title
  end

  def trade_side_title(lines, cards, open:)
    titles = lines.filter_map { |line| trade_line_title(line, cards) }
    return t("trades.row.to_choose") if lines.empty? && open

    titles.empty? ? "—" : titles.join(", ")
  end

  def trade_empty_side_label(side, friend)
    side == :own ? t("trades.side.for_friend_to_choose", name: friend_name(friend)) : t("trades.side.yours_to_choose")
  end

  def trade_open_help(friend)
    t("trades.board.open_help", name: friend_name(friend))
  end

  def trade_what_for_what(row, cards)
    t("trades.row.what_for_what", theirs: trade_side_title(row.friend_side, cards, open: row.open?),
      yours: trade_side_title(row.own_side, cards, open: row.open?))
  end

  CHIP_TONES = { yours: "alert", theirs: "accent", concluded: "lime", closed: "muted", duel_received: "gold", duel_sent: "accent", in_duel: "gold" }.freeze

  def trade_chip(row)
    return [ row.outcome == "won" ? "lime" : "muted", t("trades.chip.duelled.#{row.outcome}") ] if row.state == :duelled

    [ CHIP_TONES.fetch(row.state), t("trades.chip.#{row.state}") ]
  end

  def trade_answer_unseen?(row)
    !row.open? && Game::TradeUpdates.unseen?(current_player, row.token)
  end

  def trade_days_left(row, now: Time.current)
    [ ((row.expires_at - now) / 1.day).ceil, 1 ].max
  end

  def trade_outcome_age(row, now: Time.current)
    t("trades.outcome.#{row.outcome}", age: trade_age(row.ended_at, now:))
  end

  def trade_age(time, now: Time.current)
    seconds = [ now - time, 0 ].max
    if seconds < 1.minute then t("trades.age.now")
    elsif seconds < 1.hour then t("trades.age.minutes", count: (seconds / 1.minute).floor)
    elsif seconds < 1.day then t("trades.age.hours", count: (seconds / 1.hour).floor)
    else t("trades.age.days", count: (seconds / 1.day).floor)
    end
  end

  def trade_side_labels(row)
    name = friend_name(row.friend)
    case row.state
    when :concluded then [ t("trades.side.friend_received", name:), t("trades.side.you_received") ]
    when :closed then [ t("trades.side.friend_offered", name:), t("trades.side.you_give") ]
    when :duel_received, :duel_sent, :in_duel then [ t("trades.side.friend_stake", name:), t("trades.side.your_stake") ]
    when :duelled then trade_duelled_labels(row, name)
    else [ t("trades.side.friend_gives", name:), t("trades.side.you_give") ]
    end
  end

  def trade_board_lines(row)
    row.state == :concluded ? [ row.own_side, row.friend_side ] : [ row.friend_side, row.own_side ]
  end

  def trade_message(row, editing: false)
    return t("trades.board.editing") if editing

    name = friend_name(row.friend)
    { yours: t("trades.board.yours", name:), theirs: t("trades.board.theirs", name:),
      concluded: t("trades.board.concluded"), closed: t("trades.board.closed"), duel_received: trade_winner_takes(row),
      duel_sent: trade_winner_takes(row), in_duel: trade_locked(row), duelled: t("trades.board.duelled") }.fetch(row.state)
  end

  def trade_phone_message(row)
    case row.state
    when :duel_sent then t("trades.board.theirs", name: friend_name(row.friend))
    when :in_duel then trade_winner_takes(row)
    end
  end

  def trade_winner_takes(row) = t("trades.board.winner_takes_html", count: trade_stake_count(row))

  def trade_locked(row) = t("trades.board.locked", count: trade_stake_count(row))

  def trade_side_count(lines)
    copies = lines.sum(&:quantity)
    cards = t("trade_board.strings.cards", count: lines.size)
    copies == lines.size ? cards : t("trade_board.strings.cards_copies", count: lines.size, cards:, copies:)
  end

  def trade_card_limit(side, held_copy)
    return 0 unless held_copy

    side == :own ? held_copy.free : held_copy.quantity
  end

  def trade_card_key(view)
    "#{view.id}--s#{view.season_number}"
  end

  def trade_edition_key(edition)
    "#{edition.slug}--s#{edition.season_number}"
  end

  def trade_card_key_parts(key)
    match = CARD_KEY.match(key) or return
    [ match[1], match[2].to_i ]
  end

  def trade_card_faces(views)
    views.to_h { |view| [ trade_card_key(view), trade_card_face(view).to_str ] }
  end

  def trade_card_face(view, size: :s)
    safe_join([ render(CardComponent.new(card: view, size:, goals: goal_marks.numbers_for(view.card_id))), trade_card_goal_words(view) ])
  end

  def trade_card_goal_words(view)
    goals = goal_marks.goals_for(view.card_id)
    tag.span(goal_card_words(goals), class: "visually-hidden") if goals.any?
  end

  def trade_draft_key(player, friend) = "#{player.token}:#{friend.token}"
  def trade_counter_key(player, row) = "#{player.token}:#{row.token}:#{row.expires_at.to_i}"

  def trade_board_locals(trade, cards:, prices:, own_held: nil, friend_held: nil, picks: nil, decks: {}, editing: false, **locals)
    return {} unless trade

    if trade.state == :yours && own_held && friend_held && picks
      editor = trade_board_editor(trade.friend_side, trade.own_side, own_held:, friend_held:, picks:, prices:, decks:)
    end
    locals.merge(editing:, editor:, own_held:, friend_held:, prices:)
  end

  def trade_draft_editor(own_held:, friend_held:, picks:, prices:, decks: {}, prefill: nil)
    trade_board_editor(prefill&.lines(:take) || [], prefill&.lines(:give) || [], own_held:, friend_held:, picks:, prices:, decks:)
  end

  def trade_board_editor(friend_lines, own_lines, own_held:, friend_held:, picks:, prices:, decks: {})
    {
      friend: trade_board_side(:friend, held: friend_held, other_held: own_held, picks:, prices:, received: friend_lines),
      own: trade_board_side(:own, held: own_held, other_held: friend_held, picks:, prices:, received: own_lines, decks:),
      faces: (friend_lines + own_lines).filter_map { picks[it.card_season_id] }.uniq,
      priced: prices.any?
    }
  end

  def trade_card_price(price)
    (@trade_card_prices ||= {})[price] ||= render(AveragePriceComponent.new(price:, flag_few_sales: false))
  end

  def trade_board_root_data(focus:, editing:, editor: nil, draft_key: nil, counter_url: nil, board_url: nil, forget: nil, swap: false,
    prefilled: false)
    data = { controller: "trade-board", trade_board_editing_value: editing, trade_board_focus_value: focus,
             trade_board_forget_value: forget, trade_board_swap_value: (true if swap), trade_board_prefilled_value: (true if prefilled) }
    return data unless editor

    data.merge(
      action: screen_actions("trade-board", BOARD_ACTIONS), trade_board_draft_key_value: draft_key,
      trade_board_counter_url_value: counter_url, trade_board_board_url_value: board_url,
      trade_board_faces_url_value: faces_trades_path, trade_board_faces_batch_value: FACES_PER_REQUEST,
      trade_board_strings_value: screen_strings("trade_board.strings")
    ).merge(screen_outlets("trade-board", BOARD_ACTIONS.keys + BOARD_CHILDREN))
  end

  def trade_board_stepper(title:, value:, max:)
    { value:, max:, label: t("trade_board.strings.quantity_label", title:),
      value_text: t("trade_board.strings.value_text", count: value, max:),
      max_text: t("trade_board.strings.max", max:), max_phone_text: t("trade_board.strings.max_phone", max:) }
  end

  def trade_pick_label(pick)
    goals = goal_marks.goals_for(pick.view.card_id)
    [ t("trade_board.card_label", title: pick.view.title, owned: trade_pick_text(:owned, pick.owned) { t("trade_board.owned", count: pick.owned) }),
      (trade_pick_text(:reserved_elsewhere, pick.reserved) { t("trade_board.reserved_elsewhere", count: pick.reserved) } if pick.reserved.positive?),
      (deck_holding_words(pick.decks) if pick.decked?),
      (t("trade_board.unavailable") if pick.unavailable?),
      (trade_pick_text(:goals, goals.map(&:goal_id)) { goal_card_words(goals) } if goals.any?),
      (trade_pick_text(:price, pick.price) { average_price_words(pick.price, flag_few_sales: false) } if pick.price) ].compact.join(", ")
  end

  def trade_pick_goals(pick)
    goals = goal_marks.goals_for(pick.view.card_id)
    trade_pick_text(:goal_filters, goals.map(&:goal_id)) { goals.map { GoalMarks.filter_value(it) }.join(" ") }
  end

  def trade_pick_reserved(pick)
    count = pick.unavailable? ? 1 : pick.reserved
    trade_pick_text(:reserved, count) { t("trades.side.reserved", count:) }
  end

  def trade_pick_available(pick)
    count = [ pick.max, 0 ].max
    trade_pick_text(:available, count) { t("trade_board.available", count:) }
  end

  def trade_picker_index(side, picks)
    rows = picks.map { trade_pick_row(it) }
    tag.script(ERB::Util.json_escape(JSON.generate(rows)).html_safe, type: "application/json", data: { trade_board_target: "index", side: })
  end

  def trade_price_templates
    prices = { priced: Game::Market::EditionPrices::Price.new(average: 0, sales_used: 0), none: Game::Market::EditionPrices::NO_SALE }
    safe_join(prices.map { |sale, price| tag.template(trade_card_price(price), data: { trade_board_target: "price", sale: }) })
  end

  def trade_picker_extra_offers(editor)
    editor.slice(:friend, :own).transform_values do |board_side|
      picks = board_side[:picks]
      card_ids = picks.to_set { it.view.card_id }
      { genres: picks.filter_map { it.view.genre }.uniq.sort_by { SetLabel.genre(it) },
        goals: goal_marks.needs.select { |need| need.card_ids.any? { card_ids.include?(it) } } }
    end
  end

  def trade_picker_none(side, friend)
    side == :own ? t("trades.side.none.none_owned") : t("trades.side.none.friend_none_owned", name: friend_name(friend))
  end

  private
    def trade_pick_text(kind, value)
      (@trade_pick_texts ||= {})[[ kind, value ]] ||= yield
    end

    def trade_pick_row(pick)
      view = pick.view
      [ pick.key, view.title, view.rarity, view.genre, trade_pick_goals(pick), pick.owned, pick.reserved, pick.max, pick.copies, pick.other_copies,
        trade_pick_label(pick), trade_pick_tag(pick), trade_pick_available(pick), trade_pick_price(pick.price), trade_pick_decks(pick) ]
    end

    def trade_pick_tag(pick)
      if pick.decked? then t("decks.holding.tag")
      elsif pick.reserved.positive? then trade_pick_reserved(pick)
      end
    end

    def trade_pick_price(price)
      return if price.nil?
      return [] if price.no_sale?

      trade_pick_text(:price_row, price.average) { [ picoins(price.average), picoins_label(price.average) ] }
    end

    def trade_pick_decks(pick)
      return unless pick.decked?

      deck_holding_names(pick.decks)
    end

    def trade_board_side(side, held:, other_held:, picks:, prices:, received:, decks: {})
      copies = trade_game_copies(held, picks, count: side == :own ? :free : :quantity)
      other_copies = trade_game_copies(other_held, picks, count: :quantity)
      views = held.keys.filter_map { |id| picks[id] && [ id, picks[id] ] }
      views.sort_by! { |_, view| [ view.season_number, view.number ? 0 : 1, view.number.to_i, view.title ] }
      by_id = views.to_h do |id, view|
        row = held.fetch(id)
        [ id, BoardPick.new(key: trade_card_key(view), view:, owned: row.quantity, reserved: side == :own ? row.reserved : 0,
          max: trade_card_limit(side, row), copies: copies[view.id], other_copies: other_copies[view.id], price: prices[id], decks: decks.fetch(id, Game::DeckTags::NONE)) ]
      end
      { picks: by_id.values, lines: trade_board_initial_lines(received, by_id) }
    end

    def trade_board_initial_lines(received, picks_by_id)
      received.each_with_object([]) do |line, lines|
        pick = picks_by_id[line.card_season_id]
        next if pick.nil? || pick.unavailable? || lines.any? { it.key == pick.key } || lines.size >= Game::TradeRules.max_cards_per_side

        lines << BoardLine.new(pick:, quantity: line.quantity.clamp(1, pick.max))
      end
    end

    def trade_game_copies(held, picks, count:)
      held.each_with_object(Hash.new(0)) do |(id, row), games|
        view = picks[id] or next
        games[view.id] += row.public_send(count)
      end
    end
end
