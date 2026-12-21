require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/custom_sets"
require_relative "../support/game_sets"
require_relative "../support/trade_picker_index"
require_relative "../../app/domains/catalog/test/support/catalog_sets"
require_relative "../../app/domains/accounts/test/support/player_records"
require_relative "../../app/domains/game/test/support/game_trades"
require_relative "../../app/domains/catalog/test/support/card_seasons"
require_relative "../../app/domains/catalog/test/support/season_records"
require_relative "../../app/domains/game/test/support/goals"

class TradesControllerTest < ActionDispatch::IntegrationTest
  include Holdings
  include CustomSets
  include GameSets
  include CountingRateLimit
  include SteamSignIn
  include TradePickerIndex
  include CatalogSets
  include PlayerRecords
  include GameTrades
  include CardSeasons
  include SeasonRecords
  include Goals

  def sign_in_origin = "/fr"

  setup do
    @alice = accounts_players(:player)
    @bob = accounts_players(:moderator)
    @carol = accounts_players(:administrator)
    @alice.update!(persona_name: "Hugo")
    @bob.update!(persona_name: "Lea")
    @carol.update!(persona_name: "Max")
    @portal = catalog_card_seasons(:portal_one).id
    @soldier = catalog_card_seasons(:common_card_one).id
    @depths = catalog_card_seasons(:rare_card_one).id
    [ @bob, @carol ].each { befriend(@alice, it) }
    hold(@alice, @portal, 3)
    hold(@alice, @soldier, 1)
    hold(@bob, @depths, 2)
    hold(@carol, @depths, 1)
  end

  def befriend(first, second) = make_friends(first, second)

  def holding(player, card_season_id) = holding_of(player, card_season_id)

  def revision(trade) = { revision: trade_revision(trade.id) }

  def propose(player, recipient, offer:, request:)
    Game::ProposeTrade.new.call(player:, recipient:, offer:, request:).value!
  end

  def from_lea = propose(@bob, @alice, offer: { @depths => 1 }, request: { @portal => 2 })

  def open_from_lea = propose(@bob, @alice, offer: {}, request: { @portal => 1 })

  test "a visitor is sent to the landing" do
    trade = from_lea

    get trades_path(locale: :fr)
    assert_redirected_to home_path(locale: :fr)
    post accept_trade_path(token: trade.token, locale: :fr)
    assert_redirected_to home_path(locale: :fr)
    assert trade.reload.open?
  end

  test "the list holds the trades in progress, each with its last message and its state, and the first board shows beside the rail" do
    trade = from_lea
    propose(@alice, @carol, offer: { @soldier => 1 }, request: { @depths => 1 })
    Game::Conversations::PostMessage.new.call(player: @bob, trade_token: trade.token, body: "Ok pour moi").value!
    sign_in @alice

    get trades_path(locale: :fr)

    assert_response :success
    assert_select "title", /Échanges/
    assert_select "section.trades.trades--list.page--wide:not(.trades--lone-list)"
    assert_select ".trades-list[aria-labelledby=trades-ongoing-heading]" do
      assert_select "h2#trades-ongoing-heading.kicker", "En cours · 2"
      assert_select "a.button--primary[href=?][aria-label=?]", new_trade_path(locale: :fr), "Nouvel échange", text: "Nouvel échange"
    end
    assert_select ".trades-list--ended", 0
    rows = css_select(".trade-row")
    assert_equal 2, rows.size
    assert_equal [ "Lea", "Lea\u202F: Ok pour moi", "À vous de répondre · expire dans 7 j", "1 message non lu" ],
      [ ".trade-row__name", ".trade-row__last", ".trade-row__status", ".visually-hidden" ].map { rows[0].at_css(it).text.strip }
    assert_equal [ "1", 1 ], [ rows[0].at_css(".trades-unread[aria-hidden=true]").text, rows[0].css(".trades-turn").size ]
    assert_equal [ "Max", "Aucun message", "En attente de Max · expire dans 7 j" ],
      [ ".trade-row__name", ".trade-row__last", ".trade-row__status" ].map { rows[1].at_css(it).text.strip }
    assert_equal [ 0, 0 ], [ rows[1].css(".trades-unread").size, rows[1].css(".trades-turn").size ]
    assert_select ".trade-board .trade-board__title.kicker", "Échange avec Lea"
    assert_select ".trades-rail__trade[aria-current=true][href=?]", trade_path(token: trade.token, locale: :fr)
  end

  test "the rail starts with the new trade, then the trades in progress and the trades finished, each one link naming its state" do
    travel_to Time.utc(2026, 6, 1, 12)
    trade = from_lea
    Game::Conversations::PostMessage.new.call(player: @bob, trade_token: trade.token, body: "Hello").value!
    Game::Conversations::PostMessage.new.call(player: @bob, trade_token: trade.token, body: "Still there?").value!
    waiting = propose(@alice, @carol, offer: { @soldier => 1 }, request: { @depths => 1 })
    ended = open_from_lea
    Game::CancelTrade.new.call(player: @bob, trade_id: ended.id).value!
    sign_in @alice

    get trade_path(token: waiting.token, locale: :en)

    assert_select "nav.trades-rail[aria-label='Your trades'] ul.trades-rail__items" do
      assert_select "li.trades-rail__item:first-child a.button--primary.trades-rail__new[href=?][aria-label='New trade'][data-tip='New trade']:not([aria-current])",
        new_trade_path(locale: :en)
      assert_select ".trades-rail__new .trades-pill", 0
      assert_select "li.trades-rail__rule[aria-hidden=true]", 2
    end
    links = css_select(".trades-rail__trade")
    assert_equal [ trade_path(token: trade.token, locale: :en), trade_path(token: waiting.token, locale: :en), trade_path(token: ended.token, locale: :en) ],
      links.map { it["href"] }
    assert_equal [ "Lea, Your turn to answer · expires in 7 d, 2 unread messages", "Max, Waiting for Max · expires in 7 d", "Lea, Cancelled just now" ],
      links.map { it["aria-label"] }
    assert_equal [ "Lea · Your turn to answer · expires in 7 d", "start" ], [ links[0]["data-tip"], links[0]["data-tip-align"] ]
    assert_equal [ "2", 1 ], [ links[0].at_css(".trades-unread").text, links[0].css(".trades-turn").size ]
    assert_equal [ nil, "page", nil ], links.map { it["aria-current"] }
    assert_equal [ false, false, true ], links.map { it["class"].include?("trades-rail__trade--ended") }
  end

  test "the board of a trade the friend answered carries a seen beacon until the player has opened it; the GET writes nothing" do
    trade = propose(@alice, @bob, offer: { @portal => 1 }, request: { @depths => 1 })
    assert Game::DeclineTrade.new.call(player: @bob, trade_id: trade.id, revision: revision(trade)[:revision]).success?
    sign_in @alice

    assert_no_difference -> { trade_view_count + Rails.configuration.event_store.read.count } do
      get trade_path(token: trade.token, locale: :en)
    end

    assert_response :success
    assert_select "[data-controller=beacon][data-beacon-url-value=?]", trade_seen_path(token: trade.token, locale: :en)

    Game::MarkTradeSeen.new.call(player: @alice, trade_token: trade.token)
    get trade_path(token: trade.token, locale: :en)

    assert_select "[data-controller=beacon]", 0
  end

  test "no beacon on an open trade or on the board of the player who answered" do
    waiting = from_lea
    sign_in @alice

    get trade_path(token: waiting.token, locale: :en)
    assert_select "[data-controller=beacon]", 0

    Game::DeclineTrade.new.call(player: @alice, trade_id: waiting.id, revision: revision(waiting)[:revision])
    get trade_path(token: waiting.token, locale: :en)
    assert_select "[data-controller=beacon]", 0
  end

  test "a row of the list and an item of the rail open their trade on a page of its own; the board's own actions leave the frame" do
    travel_to Time.utc(2026, 6, 1, 12)
    trade = from_lea
    propose(@carol, @alice, offer: { @depths => 1 }, request: { @portal => 1 })
    sign_in @alice

    get trades_path(locale: :en)

    assert_select ".trades__list a.trade-row[href=?]", trade_path(token: trade.token, locale: :en)
    assert_select ".trades__layout > nav.trades-rail + .trades__list + turbo-frame#trade-board-frame.trades__content[target=_top] > .trades__stage > #trade-board"

    get trade_path(token: trade.token, locale: :en)

    assert_select ".trades__layout > nav.trades-rail + turbo-frame#trade-board-frame[target=_top] #trade-board"
    assert_select ".trades__list", 0
  end

  test "an open trade carries its thread beside the board, its field addressed to the friend, and the phone's back to the list" do
    trade = from_lea
    Game::Conversations::PostMessage.new.call(player: @bob, trade_token: trade.token, body: "Still there?").value!
    sign_in @alice

    get trade_path(token: trade.token, locale: :en)

    assert_select ".trades__stage.trades__stage--threaded > #trade-board + #trade-thread[data-controller=trade-thread]" do
      assert_select "header h2#trade-thread-heading.kicker", "Messages"
      assert_select "#thread-count-#{trade.token}", "1"
      assert_select "label.visually-hidden[for=?]", "thread-field-#{trade.token}", "Your message"
      assert_select "textarea#thread-field-#{trade.token}[placeholder=?]", "Write to Lea…"
      assert_select "button[type=submit]", "Send"
    end
    assert_select "#thread-announcements-#{trade.token}[role=status][aria-live=polite]"
    assert_select "button.trade-fold, dialog#trade-thread-sheet", 0
    assert_select "a.top-bar__phone-back[href=?]", trades_path(locale: :en), text: "List"
    assert_select "a.top-bar__phone-back[data-thread-list-back]", 0
  end

  test "the counter form of a trade keeps its thread beside the board" do
    trade = from_lea
    sign_in @alice

    get counter_trade_path(token: trade.token, locale: :en)

    assert_select ".trades__stage--threaded > #trade-board + #trade-thread"
    assert_select ".trades-rail__trade[aria-current=page][href=?]", trade_path(token: trade.token, locale: :en)
  end

  test "a closed trade's thread holds a read-only place for the unsent text" do
    trade = from_lea
    Game::CancelTrade.new.call(player: @bob, trade_id: trade.id).value!
    sign_in @alice

    get trade_path(token: trade.token, locale: :en)

    assert_select "#trade-thread form", 0
    assert_select "#trade-thread textarea[readonly][hidden][data-trade-thread-target=unsent]"
  end

  test "the board of a trade waiting for the player: its line, expiry, reserved copies and its answers grouped with its other actions" do
    trade = from_lea
    sign_in @alice

    get trade_path(token: trade.token, locale: :fr)

    assert_response :success
    assert_select ".trades--board"
    assert_select ".trades-rail__trade[aria-current=page][href=?]", trade_path(token: trade.token, locale: :fr)
    assert_select ".top-bar__phone-back[href='/fr/trades']", /Liste/
    assert_select ".trade-board" do
      assert_select ".trade-board__actions > .trade-board__decision:first-child .trade-board__pair" do
        assert_select "form:first-child[action=?] button", accept_trade_path(token: trade.token, locale: :fr), "Accepter"
        assert_select "form:last-child[action=?] button.button--danger", decline_trade_path(token: trade.token, locale: :fr), "Refuser"
      end
      assert_select ".trade-board__decision + .trade-board__action-set a[href=?]", counter_trade_path(token: trade.token, locale: :fr), "Contre-proposer"
      assert_select ".trade-chip--alert", "À vous"
      assert_select ".trade-board__expiry", /Expire dans\s+7 j/
      assert_select ".trade-board__message", "Lea vous propose cet échange."
      assert_select ".trade-side--friend .trade-side__label", "Lea donne"
      assert_select ".trade-side--friend .card", 1
      assert_select ".trade-side--own .trade-side__label", "Vous donnez"
      assert_select ".trade-side--own .trade-card__quantity", /×2/
      assert_select ".trade-side--own .trade-side__count", "1 carte · 2 ex."
      assert_select "form[action=?] button", accept_trade_path(token: trade.token, locale: :fr), "Accepter"
      assert_select "form[action=?] input[type=hidden][name=revision][value=?]", accept_trade_path(token: trade.token, locale: :fr), revision(trade)[:revision]
      assert_select "form[action=?] input[type=hidden][name=revision][value=?]", decline_trade_path(token: trade.token, locale: :fr), revision(trade)[:revision]
      assert_select "a[href=?]", counter_trade_path(token: trade.token, locale: :fr), "Contre-proposer"
      assert_select "form[action=?] button", decline_trade_path(token: trade.token, locale: :fr), "Refuser"
    end
    assert_no_match(/trade[_-]id|\svalue="#{trade.id}"/, response.body)
  end

  test "the cards the player gives show the copies given out of the copies held, red when it is all of them, on a trade waiting for them and on one they proposed" do
    sign_in @alice

    waiting = propose(@bob, @alice, offer: { @depths => 1 }, request: { @portal => 2, @soldier => 1 })
    get trade_path(token: waiting.token, locale: :fr)
    assert_select ".trade-side--own .trade-card__quantity:not(.trade-card__quantity--all)", text: /×2\/3/
    assert_select ".trade-side--own .trade-card__quantity--all", text: /×1\/1/
    assert_select ".trade-side--friend .trade-card__quantity", count: 0
    assert_select ".trade-side--friend .trade-card__new", text: "Nouveau"

    all_copies = propose(@alice, @carol, offer: { @portal => 3 }, request: { @depths => 1 })
    get trade_path(token: all_copies.token, locale: :en)
    assert_select ".trade-side--own .trade-card__quantity--all", text: /×3\/3/
    assert_select ".trade-side--friend .trade-card__quantity--all", count: 0
  end

  test "a card of an open trade links to its detail, which links back to the trade" do
    sign_in @alice
    trade = propose(@bob, @alice, offer: { @depths => 1 }, request: { @soldier => 1 })

    get trade_path(token: trade.token, locale: :en)
    link = css_select(".trade-side--friend a.card-link").first
    assert_includes link["href"], "trade=#{trade.token}"

    get link["href"]
    assert_response :success
    assert_select "a.top-bar__phone-back[href=?]", trade_path(token: trade.token, locale: :en), text: "Trade"
  end

  test "the cards the friend gives say whether the player already owns them instead of showing the friend's stock" do
    sign_in @alice
    hold(@bob, @portal, 1)

    trade = propose(@bob, @alice, offer: { @depths => 1, @portal => 1 }, request: { @soldier => 1 })
    get trade_path(token: trade.token, locale: :en)

    assert_select ".trade-side--friend .trade-card__new:not(.trade-card__owned)", text: "New", count: 1
    assert_select ".trade-side--friend .trade-card__owned", text: "Owned ×3", count: 1
    assert_select ".trade-side--friend .trade-card__quantity", text: %r{/}, count: 0
  end

  test "the proposer sees their reserved copies and cancels; the copies are released" do
    trade = propose(@alice, @bob, offer: { @portal => 2 }, request: { @depths => 1 })
    sign_in @alice

    get trade_path(token: trade.token, locale: :fr)
    assert_select ".trade-chip--accent", "En attente"
    assert_select ".trade-board__message", "En attente de la réponse de Lea."
    assert_select ".trade-side--own .trade-card__quantity", /×2\/3/
    assert_select ".trade-board__actions form button", 1

    post cancel_trade_path(token: trade.token, locale: :fr)
    assert_redirected_to trade_path(token: trade.token, locale: :fr)
    follow_redirect!
    assert_select ".toast", /Proposition annulée.*Vos cartes ne sont plus réservées\./m
    assert_select ".trade-chip--muted", "Clos"
    assert_select ".trade-board__expiry", /annulé à l'instant/
    assert_select ".trade-side--friend .trade-side__label", "Lea proposait"
    assert_select ".trade-board__actions form", 0
    assert_equal 0, holding(@alice, @portal).reserved
  end

  test "accepting swaps the cards, says what joined the collection and lowers the badge" do
    trade = from_lea
    sign_in @alice
    get home_path(locale: :fr)
    assert_select ".hub-menu a.menu-item[href='/fr/trades'] #menu-trades-badge .menu-item__badge--alert", "1"
    assert_select ".hub-menu a.menu-item[href='/fr/trades'] #menu-trades-badge .visually-hidden", ", 1 échange à voir"
    assert_select ".tab-bar a.tab-bar__tab[href='/fr/exchanges'] .tab-bar__badge--alert", "1"

    post accept_trade_path(token: trade.token, locale: :fr), params: revision(trade)
    assert_redirected_to trade_path(token: trade.token, locale: :fr)
    follow_redirect!

    assert_select ".toast", /Échange conclu.*Profondeurs bleues rejoint votre collection\./m
    assert_select ".trade-chip--lime", "Conclu"
    assert_select ".trade-board__message[tabindex='-1']", "Échange conclu."
    assert_select ".trade-board[data-controller~='trade-board'][data-trade-board-swap-value='true']"
    assert_select ".trade-side--friend .trade-side__label", "Lea a reçu"
    assert_select ".trade-side--friend .card", /Portal/
    assert_select ".trade-side--friend .trade-card__quantity", /×2/
    assert_select ".trade-side--friend .trade-card__new", 0
    assert_select ".trade-side--own .trade-side__label", "Vous avez reçu"
    assert_select ".trade-side--own .card", /Profondeurs bleues/
    assert_select ".trade-side--own .trade-card__new", "Nouveau"
    assert_select ".trades-rail__trade.trades-rail__trade--ended[aria-current=page][href=?]", trade_path(token: trade.token, locale: :fr)
    assert_equal 1, holding(@alice, @portal).quantity
    assert_equal 1, holding(@alice, @depths).quantity

    get trade_path(token: trade.token, locale: :fr)
    assert_select ".trade-board[data-controller~='trade-board']"
    assert_select "[data-trade-board-swap-value]", 0

    get home_path(locale: :fr)
    assert_select ".hub-menu a.menu-item[href='/fr/trades'] #menu-trades-badge .menu-item__badge", 0
    assert_select ".tab-bar__badge--alert", 0
  end

  test "an acceptance refused shows the reason on the board and in a toast; nothing moves" do
    trade = from_lea
    set_copies(@alice, @portal, 1)
    sign_in @alice

    post accept_trade_path(token: trade.token, locale: :fr), params: revision(trade)
    follow_redirect!

    message = I18n.t("errors.game.requested_cards_unavailable", locale: :fr)
    assert_select ".trade-board__error[role=alert]", message
    assert_select ".toast--alert", /Exemplaires insuffisants/
    assert_select ".trade-chip--alert", "À vous"
    assert trade.reload.open?
  end

  test "an answer to terms countered since the board was shown is refused with the current board; nothing moves" do
    trade = from_lea
    shown = revision(trade)
    travel(1.minute) { Game::CounterTrade.new.call(player: @alice, trade_id: trade.id, **revision(trade), offer: { @portal => 1 }, request: { @depths => 1 }).value! }
    travel(2.minutes) { Game::CounterTrade.new.call(player: @bob, trade_id: trade.id, **revision(trade), offer: { @depths => 2 }, request: { @portal => 1 }).value! }
    sign_in @alice

    [ accept_trade_path(token: trade.token, locale: :fr), decline_trade_path(token: trade.token, locale: :fr) ].each do |path|
      post path, params: shown
      assert_redirected_to trade_path(token: trade.token, locale: :fr)
      follow_redirect!

      assert_select ".trade-board__error[role=alert]", I18n.t("errors.game.trade_changed", locale: :fr)
      assert_select ".trade-chip--alert", "À vous"
      assert_select ".trade-side--friend .trade-card__quantity", /×2/
      assert_select "form[action=?] input[name=revision][value=?]", accept_trade_path(token: trade.token, locale: :fr), revision(trade)[:revision]
    end
    assert trade.reload.open?
    assert_equal [ 3, 0 ], [ holding(@alice, @portal).quantity, holding(@alice, @portal).reserved ]
  end

  test "an answer without the version shown is refused" do
    trade = from_lea
    sign_in @alice

    post accept_trade_path(token: trade.token, locale: :fr)
    assert_equal I18n.t("errors.game.trade_changed", locale: :fr), flash[:alert]
    post decline_trade_path(token: trade.token, locale: :fr)
    assert_equal I18n.t("errors.game.trade_changed", locale: :fr), flash[:alert]
    post counter_trade_path(token: trade.token, locale: :fr), params: { give: { "portal--s1" => "1" }, take: { "blue-depths--s1" => "1" } }
    assert_equal I18n.t("errors.game.trade_changed", locale: :fr), flash[:alert]
    assert trade.reload.open?
    assert_equal @bob.id, trade.proposer_id
  end

  def counter_form_revision
    css_select("form#trade-counter-form input[type=hidden][name=revision]").sole["value"]
  end

  test "a counter from a tab showing terms the friend has since changed is refused on the board's new terms; one from the fresh board goes through" do
    trade = from_lea
    sign_in @alice
    get trade_path(token: trade.token, locale: :fr)
    stale_tab = counter_form_revision
    travel(1.minute) do
      post counter_trade_path(token: trade.token, locale: :fr),
        params: { revision: stale_tab, give: { "portal--s1" => "1" }, take: { "blue-depths--s1" => "1" } }
    end
    travel(2.minutes) { Game::CounterTrade.new.call(player: @bob, trade_id: trade.id, **revision(trade), offer: { @depths => 2 }, request: { @portal => 1 }).value! }
    lea_terms = trade.items.reload.map { [ it.side, it.card_season_id, it.quantity ] }.sort

    travel(3.minutes) do
      post counter_trade_path(token: trade.token, locale: :fr),
        params: { revision: stale_tab, give: { "portal--s1" => "3" }, take: { "blue-depths--s1" => "1" } }
    end
    assert_redirected_to trade_path(token: trade.token, locale: :fr)
    follow_redirect!

    assert_select ".trade-board__error[role=alert]", I18n.t("errors.game.trade_changed", locale: :fr)
    assert_select ".trade-chip--alert", "À vous"
    assert_select ".trade-side--friend .trade-card__quantity", /×2/
    assert_equal revision(trade)[:revision], counter_form_revision
    trade.reload
    assert_equal [ @bob.id, lea_terms ], [ trade.proposer_id, trade.items.map { [ it.side, it.card_season_id, it.quantity ] }.sort ]
    assert_equal [ 0, 2 ], [ holding(@alice, @portal).reserved, holding(@bob, @depths).reserved ]

    travel(4.minutes) do
      post counter_trade_path(token: trade.token, locale: :fr),
        params: { revision: counter_form_revision, give: { "portal--s1" => "3" }, take: { "blue-depths--s1" => "1" } }
    end
    assert_redirected_to trade_path(token: trade.token, locale: :fr)
    assert_equal @alice.id, trade.reload.proposer_id
    assert_equal [ 3, 0 ], [ holding(@alice, @portal).reserved, holding(@bob, @depths).reserved ]
  end

  test "sending again terms already open with the friend returns to the draft with the refusal" do
    propose(@alice, @bob, offer: { @portal => 2 }, request: { @depths => 1 })
    sign_in @alice

    post trades_path(locale: :fr), params: { friend: @bob.token, give: { "portal--s1" => "2" }, take: { "blue-depths--s1" => "1" } }

    assert_redirected_to new_trade_path(friend: @bob.token, locale: :fr)
    follow_redirect!
    assert_select ".trade-board__error[role=alert]", "Vous avez déjà envoyé cette proposition à Lea."
    assert_equal 1, trade_count
    assert_equal 2, holding(@alice, @portal).reserved
  end

  test "a closed trade offers a new one with the friend, while they are still friends" do
    trade = from_lea
    sign_in @alice
    post decline_trade_path(token: trade.token, locale: :fr), params: revision(trade)

    get trade_path(token: trade.token, locale: :fr)
    assert_select ".trade-board__actions a.button--primary[href=?]", new_trade_path(locale: :fr, friend: @bob.token), "Nouvel échange avec Lea"

    delete_every_friendship!
    get trade_path(token: trade.token, locale: :fr)
    assert_select ".trade-board__actions a", 0
  end

  test "a closed trade with a private friend, or while private, shows why trades are closed instead" do
    trade = from_lea
    sign_in @alice
    post decline_trade_path(token: trade.token, locale: :fr), params: revision(trade)

    @bob.update_columns(visibility: "private")
    get trade_path(token: trade.token, locale: :fr)
    assert_select ".trade-board__actions a.button", 0
    assert_select ".trade-board__actions .trades-closed", "Le profil de Lea est privé\u202F: échanges fermés."

    @bob.update_columns(visibility: "friends_only")
    get trade_path(token: trade.token, locale: :fr)
    assert_select ".trade-board__actions a.button--primary", "Nouvel échange avec Lea"

    @alice.update_columns(visibility: "private")
    get trade_path(token: trade.token, locale: :fr)
    assert_select ".trade-board__actions a.button", 0
    assert_select ".trade-board__actions .trades-closed", /Votre profil est privé\u202F: les échanges sont fermés\./
    assert_select ".trade-board__actions .trades-closed a[href=?]", settings_path(locale: :fr), "RÉGLAGES"
  end

  test "accepting or countering a trade whose proposer went private moves nothing and names them" do
    trade = from_lea
    sign_in @alice
    @bob.update_columns(visibility: "private")

    post accept_trade_path(token: trade.token, locale: :fr), params: revision(trade)
    follow_redirect!
    assert_select ".toast--alert", /Le profil de Lea est privé\u202F: échanges fermés\./
    assert_equal "open", trade.reload.status

    post counter_trade_path(token: trade.token, locale: :fr), params: { **revision(trade), give: { "portal--s1" => "1" }, take: { "blue-depths--s1" => "1" } }
    follow_redirect!
    assert_select ".toast--alert", /Le profil de Lea est privé\u202F: échanges fermés\./
    assert_equal "open", trade.reload.status
    assert_equal 2, holding(@bob, @depths).quantity
  end

  test "the counter form edits both sides' quantities and sends the counter-proposal" do
    trade = from_lea
    sign_in @alice

    get counter_trade_path(token: trade.token, locale: :fr)
    assert_response :success
    assert_select ".trade-board--editing form[action=?][method=post] input[type=hidden][name=revision][value=?]",
      counter_trade_path(token: trade.token, locale: :fr), revision(trade)[:revision]
    assert_select ".trade-side--editing", 2
    assert_select ".trade-board__message", "Modifiez ce que vous donnez et ce que vous demandez, puis renvoyez."
    assert_select ".trade-side--own.trade-side--editing li[data-key='portal--s1']" do
      assert_select "input[type=hidden][name='give[portal--s1]'][value='2'][form='trade-counter-form']"
      assert_select ".stepper[aria-valuenow='2'][aria-valuemax='3']"
    end
    assert_select ".trade-side--friend.trade-side--editing li[data-key='blue-depths--s1']" do
      assert_select "input[type=hidden][name='take[blue-depths--s1]'][value='1'][form='trade-counter-form']"
      assert_select ".stepper[aria-valuenow='1'][aria-valuemax='2']"
    end
    assert_select "button[type=submit]", "Renvoyer la contre-proposition"
    assert_select "a[href=?]", trade_path(token: trade.token, locale: :fr), "Annuler les modifications"

    round = "#{@alice.token}:#{trade.token}:#{trade.expires_at.to_i}"
    post counter_trade_path(token: trade.token, locale: :fr), params: { **revision(trade), give: { "portal--s1" => "1" }, take: { "blue-depths--s1" => "2" } }
    assert_redirected_to trade_path(token: trade.token, locale: :fr)
    follow_redirect!

    assert_select ".toast", /Proposition envoyée.*Lea a 7 jours pour répondre\./m
    assert_select ".trade-chip--accent", "En attente"
    assert_select ".trade-board[data-trade-board-forget-value=?]", round
    trade.reload
    assert_equal @alice.id, trade.proposer_id
    assert_equal({ "offer" => [ [ @portal, 1 ] ], "request" => [ [ @depths, 2 ] ] },
      trade.items.group_by(&:side).transform_values { |items| items.map { [ it.card_season_id, it.quantity ] } })
    assert_equal 1, holding(@alice, @portal).reserved
    assert_equal 0, holding(@bob, @depths).reserved
  end

  test "a counter that empties the player's own side is sent as an open request, reserving nothing" do
    trade = from_lea
    sign_in @alice

    post counter_trade_path(token: trade.token, locale: :fr), params: { **revision(trade), give: { "portal--s1" => "0" }, take: { "blue-depths--s1" => "1" } }

    assert_redirected_to trade_path(token: trade.token, locale: :fr)
    follow_redirect!
    assert_select ".toast", /Proposition envoyée.*Lea a 7 jours pour choisir ce qui lui plaît en retour\./m
    assert_select ".trade-side--own .trade-side__open", "À choisir par Lea"
    assert_equal @alice.id, trade.reload.proposer_id
    assert_equal [ "request" ], trade.items.map(&:side)
    assert_equal 0, holding(@alice, @portal).reserved
    assert_equal 0, holding(@bob, @depths).reserved
  end

  def board_cards(side) = picker_index(side).map { it.values_at(:key, :owned, :reserved, :max, :copies, :other_copies) }

  def board_lines = css_select("[data-trade-board-target='line']").map { [ it["data-side"], it["data-key"], it["data-quantity"].to_i ] }

  def board_strings = JSON.parse(css_select("#trade-board").sole["data-trade-board-strings-value"])

  test "the counter form renders the trade board with both holders' cards, the received lines and their faces" do
    hold(@bob, @soldier, 3)
    trade = from_lea
    propose(@alice, @carol, offer: { @portal => 1 }, request: { @depths => 1 })
    sign_in @alice

    get counter_trade_path(token: trade.token, locale: :fr)
    assert_response :success
    board = css_select("section#trade-board.trade-board--editing[data-editing][data-controller='trade-board']").sole
    assert_equal "side", board["data-trade-board-focus-value"]
    assert_equal "#{@alice.token}:#{trade.token}:#{trade.reload.expires_at.to_i}", board["data-trade-board-draft-key-value"]
    assert_equal "/fr/trades/faces", board["data-trade-board-faces-url-value"]
    assert_equal TradesHelper::FACES_PER_REQUEST.to_s, board["data-trade-board-faces-batch-value"]
    assert_select ".trade-side--own.trade-side--editing[data-controller='trade-board-side'][data-field='give'] li[data-key='portal--s1']" do
      assert_select "input[type=hidden][name='give[portal--s1]'][value='2'][form='trade-counter-form']"
      assert_select ".stepper[aria-label='Exemplaires de Portal'][aria-valuenow='2'][aria-valuemax='2']"
      assert_select ".trade-card__remove[aria-label='Retirer Portal']"
    end
    assert_select ".trade-side--friend.trade-side--editing[data-field='take'] li[data-key='blue-depths--s1'] input[name='take[blue-depths--s1]'][value='1']"
    assert_select ".trade-side--own.trade-side--editing .trade-add", /Placer mes cartes/
    assert_select ".trade-side--own .trade-side__help[hidden]", "Laissez ce côté vide\u202F: Lea choisira ce qui lui plaît en retour."
    assert_select ".trade-side--friend .trade-side__help", 0
    assert_select ".trade-board__message.trade-board__edit-only", "Modifiez ce que vous donnez et ce que vous demandez, puis renvoyez."
    assert_select ".trade-board__message.trade-board__read-only", "Lea vous propose cet échange."
    assert_select ".trade-board__actions form#trade-counter-form.trade-board__edit-only[data-controller='trade-board-send'] #trade-send-reason[hidden]",
      "Placez au moins une carte du côté de Lea."
    assert_select ".trade-board__actions .trade-board__action-set.trade-board__read-only [data-action='click->trade-board#edit']"

    assert_select "dialog#trade-picker.trade-picker[data-controller='trade-board-picker'][aria-labelledby='trade-picker-title']" do
      assert_select "#trade-picker-title .trade-picker__title[data-for='friend']", "Choisir dans la collection de Lea"
      assert_select "#trade-picker-title .trade-picker__title-short[data-for='friend']", "Cartes de Lea"
      assert_select "#trade-picker-title .trade-picker__title[data-for='own']", "Placer mes cartes"
      assert_select ".trade-picker__empty[data-reason='none'] [data-for='friend']", I18n.t("trades.side.none.friend_none_owned", name: "Lea", locale: :fr)
      assert_select ".trade-picker__empty[data-reason='none'] [data-for='own']", I18n.t("trades.side.none.none_owned", locale: :fr)
      assert_select ".trade-picker__empty[data-reason='reserved']", /#{Regexp.escape(I18n.t("trades.side.none.all_reserved", locale: :fr))}/
      assert_select "template[data-trade-board-picker-target='stepperTemplate'] .stepper[role=spinbutton]"
    end
    assert_equal [ [ "tin-soldier--s1", 1, 0, 1, 1, 3 ], [ "portal--s1", 3, 1, 2, 2, 0 ] ], board_cards(:own)
    assert_equal [ [ "tin-soldier--s1", 3, 0, 3, 3, 1 ], [ "blue-depths--s1", 2, 0, 2, 2, 0 ] ], board_cards(:friend)
    assert_equal "Portal, 3 exemplaires, 1 réservé ailleurs", picker_card(:own, "portal--s1")[:label]
    assert_select ".trade-pick", 1, "the picker sends one empty item to draw its cards from"
    assert_select "template[data-trade-board-picker-target='pickTemplate'] .trade-pick .trade-pick__toggle[aria-pressed='false']:not([aria-label])"
    assert_select ".trade-pick .card", 0, "no card of the picker carries its face"

    assert_equal [ [ "friend", "blue-depths--s1", 1 ], [ "own", "portal--s1", 2 ] ], board_lines
    faces = css_select("template[data-trade-board-target='face']")
    assert_equal %w[blue-depths--s1 portal--s1], faces.map { it["data-key"] }.sort, "the faces of the lines' cards only"
    assert_includes faces.find { it["data-key"] == "portal--s1" }.inner_html, "card--s"

    strings = board_strings
    assert_equal I18n.t("trade_board.strings", locale: :fr).keys.map { it.to_s.camelize(:lower) }.sort, strings.keys.sort
    assert_equal({ "zero" => "0 carte", "one" => "%{count} carte", "other" => "%{count} cartes" }, strings.fetch("cards"))
    assert_equal "Retirer %{title}", strings.fetch("remove")
    assert_no_match(/style=|card_season_id|trade[_-]id|name="[^"]*(?:trade|_id)[^"]*"[^>]*\svalue="#{trade.id}"/, board.to_html)
  end

  test "a board the player can counter sends each side's whole collection as an index, drawing no picker card; a board awaiting the friend sends none" do
    _season, cards = published_cards(TradesHelper::FACES_PER_REQUEST + 4)
    hold_all(@alice, cards)
    trade = propose(@bob, @alice, offer: { @depths => 1 }, request: { cards.last => 1 })
    sign_in @bob
    get trade_path(token: trade.token, locale: :fr)
    assert_response :success
    assert_select "script[data-trade-board-target=index]", 0
    assert_select "#trade-picker", 0

    sign_in @alice
    get trade_path(token: trade.token, locale: :fr)
    assert_equal 2, css_select("script[data-trade-board-target=index]").size

    get counter_trade_path(token: trade.token, locale: :fr)
    assert_response :success
    own = picker_index(:own)
    assert_equal cards.size + 2, own.size
    assert_equal [ "blue-depths--s1" ], picker_index(:friend).map { it[:key] }
    line = board_lines.find { it.first == "own" }
    assert_includes own.map { it[:key] }, line.second
    assert_select ".trade-side--own.trade-side--editing li[data-key=?] .trade-card__remove[aria-label^='Retirer Seed']", line.second
    assert_select ".trade-pick", 1, "only the item every picker card is drawn from"
    assert_no_match(/card_season_id|"id"/, css_select("script[data-trade-board-target=index]").map(&:text).join)
  end

  def get_faces(keys)
    get "#{faces_trades_path(locale: :fr)}?#{keys.map { "keys%5B%5D=#{CGI.escape(it)}" }.join("&")}", headers: { "Accept" => "application/json" }
  end

  def faces_of(keys)
    get_faces(keys)
    assert_response :success
    response.parsed_body.fetch("faces")
  end

  test "the faces of published cards by key, a small card face for each, in the URL's locale" do
    sign_in @alice

    faces = faces_of(%w[portal--s1 golden-crown--s1])

    assert_equal %w[golden-crown--s1 portal--s1], faces.keys.sort
    assert_includes faces.fetch("portal--s1"), "card--s"
    assert_includes faces.fetch("golden-crown--s1"), "Couronne d&#39;or"
    assert_no_match(/style=/, faces.values.join)
    assert_no_match(/"id"|card_season_id/, response.body)
  end

  def bookmark_numbers(scope) = css_select("#{scope} .card > .card__goals > .goal-bookmark").map { it.text.to_i }

  test "the board of a trade marks the viewer's goal cards on both sides and names them for a screen reader" do
    trade = from_lea
    goal_on(@portal, @depths, @soldier)
    sign_in @alice

    get trade_path(token: trade.token, locale: :fr)

    assert_response :success
    assert_equal [ 1 ], bookmark_numbers(".trade-side--friend")
    assert_equal [ 1 ], bookmark_numbers(".trade-side--own")
    assert_select ".trade-side--own .trade-card .visually-hidden", /\Aobjectif 1.+Objectif 1\z/
    assert_select ".trade-side--friend .trade-card .visually-hidden", /\Aobjectif 1.+Objectif 1\z/
    assert_select ".trade-board .card__goals[aria-hidden=true]", minimum: 2
    assert_no_match(/style=/, css_select(".trade-board").to_html)
  end

  test "the friend sees only the bookmarks of their own goals on the same trade" do
    trade = from_lea
    goal_on(@portal, @soldier, catalog_card_seasons(:uncommon_card_one).id)
    abysses = [ @depths, @soldier, catalog_card_seasons(:legendary_card_one).id ]
    Game::AddGoal.new.call(player: @bob, custom_set: create_custom_set(@bob, name: "Abysses", card_ids: Catalog::CardSeasonFacts.call.where(id: abysses).pluck(:card_id)).token).value!
    sign_in @bob

    get trade_path(token: trade.token, locale: :fr)

    assert_equal [ 1 ], bookmark_numbers(".trade-side--own")
    assert_empty bookmark_numbers(".trade-side--friend")
    assert_select ".trade-side--own .trade-card .visually-hidden", /\Aobjectif 1.+Abysses\z/
  end

  test "the draft board, the counter board and the faces the editor fetches carry the viewer's bookmarks" do
    trade = from_lea
    goal_on(@portal, @depths, catalog_card_seasons(:uncommon_card_one).id)
    sign_in @alice

    get new_trade_path(friend: @bob.token, locale: :fr)
    assert_response :success
    labels = (picker_index(:friend) + picker_index(:own)).map { it[:label] }
    assert labels.any? { it.end_with?("Objectif 1") }

    get counter_trade_path(token: trade.token, locale: :fr)
    assert_response :success
    assert_select ".trade-card--editing .card__goals .goal-bookmark", text: "1", minimum: 1
    assert_select ".trade-card--editing .visually-hidden", { text: /\Aobjectif 1.+Objectif 1\z/, minimum: 1 }

    faces = faces_of(%w[portal--s1 tin-soldier--s1])
    assert_includes faces.fetch("portal--s1"), "card__goals"
    assert_match(/objectif 1.+Objectif 1/, faces.fetch("portal--s1"))
    assert_not_includes faces.fetch(faces.keys.find { it != "portal--s1" }), "card__goals"
  end

  test "unknown, malformed and draft-season keys get no face" do
    draft_season = draft_season!(number: 2)
    edition!(card: catalog_cards(:portal), season: draft_season, prestige_score: 0.5, rating: 90)
    sign_in @alice

    faces = faces_of([ "portal--s1", "portal--s2", "no-such-card--s1", "portal", "portal--sx", "--s1", "portal--s1\n" ])

    assert_equal [ "portal--s1" ], faces.keys
  end

  test "keys past the per-request limit are ignored" do
    sign_in @alice
    padding = Array.new(TradesHelper::FACES_PER_REQUEST) { "no-such-card-#{it}--s1" }

    assert_equal({}, faces_of(padding + [ "portal--s1" ]))
    assert_equal [ "portal--s1" ], faces_of(padding.drop(1) + [ "portal--s1" ]).keys
  end

  test "no keys, or keys that are not a list, get no faces" do
    sign_in @alice

    get faces_trades_path(locale: :fr)
    assert_equal({ "faces" => {} }, response.parsed_body)
    get faces_trades_path(locale: :fr), params: { keys: { portal: "portal--s1" } }
    assert_equal({ "faces" => {} }, response.parsed_body)
  end

  test "a visitor asking for faces is refused as signed out" do
    get_faces([ "portal--s1" ])

    assert_response :unauthorized
    assert_equal "sign_in_required", response.parsed_body.dig("error", "code")
    get faces_trades_path(locale: :fr), params: { keys: [ "portal--s1" ] }
    assert_redirected_to home_path(locale: :fr)
  end

  test "a counter places cards the side's holder holds that were not on it" do
    hold(@bob, @soldier, 3)
    trade = from_lea
    sign_in @alice

    post counter_trade_path(token: trade.token, locale: :fr),
      params: { **revision(trade), give: { "portal--s1" => "1", "tin-soldier--s1" => "1" }, take: { "tin-soldier--s1" => "2" } }

    assert_redirected_to trade_path(token: trade.token, locale: :fr)
    trade.reload
    assert_equal @alice.id, trade.proposer_id
    assert_equal({ "offer" => [ [ @soldier, 1 ], [ @portal, 1 ] ].sort, "request" => [ [ @soldier, 2 ] ] },
      trade.items.group_by(&:side).transform_values { |items| items.map { [ it.card_season_id, it.quantity ] }.sort })
    assert_equal 1, holding(@alice, @soldier).reserved
    assert_equal 0, holding(@bob, @depths).reserved
  end

  test "a counter naming a card its holder does not hold is refused, and nothing changes" do
    trade = from_lea
    sign_in @alice

    post counter_trade_path(token: trade.token, locale: :fr), params: { **revision(trade), give: { "blue-depths--s1" => "1" }, take: { "blue-depths--s1" => "1" } }
    assert_redirected_to counter_trade_path(token: trade.token, locale: :fr)
    follow_redirect!
    assert_select ".trade-board__error", I18n.t("errors.game.invalid_offer", locale: :fr)

    post counter_trade_path(token: trade.token, locale: :fr), params: { **revision(trade), give: { "portal--s1" => "1" }, take: { "golden-crown--s1" => "1" } }
    follow_redirect!
    assert_select ".trade-board__error", I18n.t("errors.game.invalid_request", locale: :fr)
    assert_equal @bob.id, trade.reload.proposer_id
    assert_equal 1, holding(@bob, @depths).reserved
  end

  test "the counter form is only for the player's turn, and a counter sent off turn says why on the board" do
    trade = propose(@alice, @bob, offer: { @portal => 1 }, request: { @depths => 1 })
    sign_in @alice

    get counter_trade_path(token: trade.token, locale: :fr)
    assert_redirected_to trade_path(token: trade.token, locale: :fr)

    post counter_trade_path(token: trade.token, locale: :fr), params: { **revision(trade), give: { "portal--s1" => "1" }, take: { "blue-depths--s1" => "1" } }
    follow_redirect!
    follow_redirect!
    assert_select ".trade-board__error", I18n.t("errors.game.not_allowed", locale: :fr)
  end

  test "a draft with a friend: an empty board in edition, kept in the browser, nothing on the server" do
    propose(@alice, @carol, offer: { @soldier => 1 }, request: { @depths => 1 })
    sign_in @alice

    assert_no_difference -> { trade_count } do
      get new_trade_path(locale: :fr, friend: @bob.token)
    end

    assert_response :success
    assert_select "title", /Échange avec Lea/
    assert_select ".trades-rail__trade", 1
    assert_select ".trades-rail__new[aria-current=page]"
    assert_select "#trade-board.trade-board--editing[data-editing][data-controller='trade-board'][data-trade-board-draft-key-value=?]", "#{@alice.token}:#{@bob.token}" do
      assert_select ".trade-board__title", "Échange avec Lea"
      assert_select ".trade-chip--accent", "Brouillon"
      assert_select ".trade-board__expiry", "Valable 7 jours après l'envoi"
      assert_select ".trade-side--editing", 2
      assert_select ".trade-side--friend .trade-side__label", "Lea donne"
      assert_select ".trade-side--own .trade-side__label", "Vous donnez"
      assert_select ".trade-side__count", { count: 2, text: "0 carte" }
      assert_select ".trade-board__message", "Choisissez les cartes de chaque côté."
      assert_select ".trade-side--own .trade-side__help", "Laissez ce côté vide\u202F: Lea choisira ce qui lui plaît en retour."
      assert_select ".trade-side--friend .trade-side__help", 0
      assert_select "#trade-send-reason", "Placez au moins une carte du côté de Lea."
      assert_select "form#trade-draft-form[action=?][data-controller='trade-board-send']", trades_path(locale: :fr) do
        assert_select "input[type=hidden][name=friend][value=?]", @bob.token
        assert_select "button[type=submit]", "Envoyer la proposition"
        assert_select "[data-action='click->trade-board#abandon'] a[href=?]", trades_path(locale: :fr), "Abandonner"
      end
    end

    assert_equal "heading", css_select("#trade-board").sole["data-trade-board-focus-value"]
    assert_select ".trade-board__read-only", 0
    assert_select ".trade-side--editing li[data-key]", 0
    assert_select ".trade-side--editing template[data-trade-board-side-target='lineTemplate'] input[type=hidden][form='trade-draft-form']", 2
    assert_select ".trade-side--own .trade-side__help:not([hidden])"
    assert_empty board_lines
    assert_select "template[data-trade-board-target='face']", 0
    assert_equal [ "blue-depths--s1" ], board_cards(:friend).map(&:first)
    assert_equal [ [ "tin-soldier--s1", 0 ], [ "portal--s1", 3 ] ], board_cards(:own).map { it.values_at(0, 3) }
    assert_equal [ 0, "Réservée" ], picker_card(:own, "tin-soldier--s1").values_at(:max, :tag)
  end

  test "the draft board wires every child action and outlet from its root, and carries no style" do
    sign_in @alice

    get new_trade_path(locale: :fr, friend: @bob.token)

    root = css_select("#trade-board").sole
    TradesHelper::BOARD_ACTIONS.each do |child, events|
      events.each { |event, method| assert_includes root["data-action"].split, "#{child}:#{event}->trade-board##{method}" }
      assert_select "#trade-board [data-controller=#{child}]"
      assert_equal "#trade-board [data-controller~='#{child}']", root["data-trade-board-#{child}-outlet"]
    end
    assert_select "#trade-board [data-controller=trade-board-send]"
    assert_equal "#trade-board [data-controller~='trade-board-send']", root["data-trade-board-trade-board-send-outlet"]
    assert_select "[style]", 0
  end

  def second_edition(card_season_id)
    season = Catalog::SeasonFacts.call.find_by(number: 2) || published_season!(number: 2)
    insert_edition!(card_season_id, season_id: season.id)
  end

  test "each card of a draft carries both players' copies of its game, over every edition" do
    hold(@bob, @soldier, 1)
    hold(@bob, second_edition(@soldier), 1)
    hold(@bob, second_edition(@portal), 1)
    sign_in @alice

    get new_trade_path(locale: :fr, friend: @bob.token)

    assert_equal [ [ "tin-soldier--s1", 1, 2, 1 ], [ "blue-depths--s1", 2, 2, 0 ], [ "tin-soldier--s2", 1, 2, 1 ], [ "portal--s2", 1, 1, 3 ] ],
      board_cards(:friend).map { it.values_at(0, 1, 4, 5) }
    assert_equal [ [ "tin-soldier--s1", 1, 1, 2 ], [ "portal--s1", 3, 3, 1 ] ], board_cards(:own).map { it.values_at(0, 1, 4, 5) }
    chips = ->(side) { css_select(".trade-picker__compare label[data-for='#{side}']").to_h { [ it.at_css("input")["value"], it.text.strip ] } }
    assert_equal({ "duplicates" => "Ses doublons", "missing" => "Absentes de ma collection", "shared" => "En commun" }, chips.call(:friend))
    assert_equal({ "duplicates" => "Mes doublons", "missing" => "Absentes de sa collection", "available" => "Disponibles" }, chips.call(:own))
    assert_select ".trade-picker__compare legend", "Collections"
    assert_select "a.filter-row__pastille[href='#trade-picker-filter-sheet'][data-bottom-sheet-opens=trade-picker-filter-sheet]", /Filtres/
    assert_select ".filter-row__pastille .filter-row__count[hidden] .visually-hidden", "Filtres actifs\u202F:"
    assert_select "#trade-picker-filter-sheet.bottom-sheet .trade-picker__compare"
    assert_no_match(/card_season_id|style=/, css_select("#trade-board").sole.to_html)
  end

  test "the player's copies already given in another trade no longer count toward their duplicates" do
    holding(@alice, @soldier).update!(quantity: 2)
    propose(@alice, @carol, offer: { @soldier => 1, @portal => 1 }, request: { @depths => 1 })
    sign_in @alice

    get new_trade_path(locale: :fr, friend: @bob.token)

    assert_equal [ [ "tin-soldier--s1", 2, 1, 1, 1 ], [ "portal--s1", 3, 1, 2, 2 ] ],
      board_cards(:own).map { it.values_at(0, 1, 2, 3, 4) }
  end

  test "the picker's filter sheet offers each side's goals and genres, and each card carries its own" do
    sign_in @alice
    get new_trade_path(locale: :fr, friend: @bob.token)
    assert_select "#trade-picker-filter-sheet input[data-trade-board-picker-target=genre]", 0

    set_main_theme(@portal, "puzzle")
    set_main_theme(@depths, "horror")
    goal_on(@portal, @depths)
    token = Game::GoalNeeds.targets(@alice).sole.custom_set_token

    get new_trade_path(locale: :fr, friend: @bob.token)

    chips = ->(side, target) { css_select("#trade-picker-filter-sheet input[data-trade-board-picker-target=#{target}][data-for=#{side}]").map { it["value"] } }
    assert_equal [ "horror" ], chips.call(:friend, :genre)
    assert_equal [ "puzzle" ], chips.call(:own, :genre)
    assert_equal [ token ], chips.call(:friend, :goal)
    assert_equal [ token ], chips.call(:own, :goal)
    assert_select "#trade-picker-filter-sheet fieldset[data-for=own] legend", "Objectifs"
    assert_select "#trade-picker-filter-sheet fieldset[data-for=own] legend", "Genre"
    assert_equal [ "puzzle", token ], picker_card(:own, "portal--s1").values_at(:genre, :goals)
    assert_equal [ "horror", token ], picker_card(:friend, "blue-depths--s1").values_at(:genre, :goals)
    assert_equal [ nil, "" ], picker_card(:own, "tin-soldier--s1").values_at(:genre, :goals)
  end

  test "a draft for someone who is not a friend is refused and leads back to the trades" do
    sign_in @alice
    befriend(@alice, accounts_players(:banned))
    unfriend!(@alice, @carol)

    [ @alice.token, "1" * 24, "", accounts_players(:banned).token, @carol.token ].each do |token|
      get new_trade_path(locale: :fr, friend: token)
      assert_redirected_to trades_path(locale: :fr)
      assert_equal I18n.t("errors.game.not_friends", locale: :fr), flash[:alert]
    end
  end

  test "a new trade without a friend opens the friends beside the rail, one link per friend leading to the draft" do
    sign_in @alice

    get new_trade_path(locale: :fr)

    assert_response :success
    assert_select "title", /Nouvel échange/
    assert_select ".trades--board .trades__list", 0
    assert_select ".trades-rail__new[aria-current=page]"
    assert_select ".top-bar__phone-back[href=?]", trades_path(locale: :fr)
    assert_select ".trade-board", 0
    assert_select ".trades__content > .trades__chooser > section.trade-chooser.panel[aria-labelledby=trade-chooser-heading]" do
      assert_select "h2#trade-chooser-heading.kicker", "Vos amis"
      assert_select ".trades-panel-head__count", "2"
      assert_select "ul.trade-chooser__friends li.trade-chooser__friend", 2
    end
    { @bob => "Lea", @carol => "Max" }.each do |friend, name|
      row = css_select(".trade-chooser__friend").find { it.at_css(".trade-chooser__name").text == name }
      link = row.at_css("a.trade-chooser__row")
      assert_equal new_trade_path(friend: friend.token, locale: :fr), link["href"]
      assert link.at_css(".friends__presence"), "#{name}'s row shows their presence"
      assert link.at_css(".chevron-icon"), "#{name}'s row ends with the chevron"
    end

    get css_select(".trade-chooser__friend a.trade-chooser__row").first["href"]
    assert_response :success
    assert_select ".trade-board--editing .trade-board__title", /Échange avec (Lea|Max)/
  end

  test "the chooser shows a private friend's closed line instead of the trade button" do
    sign_in @alice
    @bob.update_columns(visibility: "private")

    get new_trade_path(locale: :fr)

    lea, max = %w[Lea Max].map { |name| css_select(".trade-chooser__friend").find { it.at_css(".trade-chooser__name").text == name } }
    assert_equal "Le profil de Lea est privé\u202F: échanges fermés.", lea.at_css(".trade-chooser__row--closed .trades-closed").text.strip
    assert_nil lea.at_css("a")
    assert_nil lea.at_css(".friends__presence")
    assert_equal new_trade_path(friend: @carol.token, locale: :fr), max.at_css("a.trade-chooser__row")["href"]
  end

  test "the chooser of a private player shows the own-private closed line with its settings link on every row" do
    sign_in @alice
    @alice.update_columns(visibility: "private")

    get new_trade_path(locale: :fr)

    assert_select ".trade-chooser__friend", 2
    assert_select ".trade-chooser__friend a.trade-chooser__row", 0
    assert_select ".trade-chooser__friend .trades-closed", text: /Votre profil est privé\u202F: les échanges sont fermés\./, count: 2
    assert_select ".trade-chooser__friend .trades-closed a[href=?]", settings_path(locale: :fr), text: "RÉGLAGES", count: 2
  end

  test "the chooser of a player without friends points to the invite panel" do
    delete_every_friendship!
    sign_in @alice

    get new_trade_path(locale: :fr)

    assert_response :success
    assert_select ".trade-chooser__friend", 0
    assert_select ".trade-chooser .empty-state", /Aucun ami pour l'instant\./ do
      assert_select "a[href=?]", friends_path(locale: :fr, anchor: "friends-invite"), "Invitez-en un avec votre lien ou votre code."
    end
  end

  test "a draft for a private friend, or while private, goes back to the list with the reason" do
    sign_in @alice
    @bob.update_columns(visibility: "private")

    get new_trade_path(locale: :fr, friend: @bob.token)
    assert_redirected_to trades_path(locale: :fr)
    follow_redirect!
    assert_select ".toast--alert", /Le profil de Lea est privé\u202F: échanges fermés\./

    @bob.update_columns(visibility: "public")
    @alice.update_columns(visibility: "private")
    get new_trade_path(locale: :fr, friend: @bob.token)
    assert_redirected_to trades_path(locale: :fr)
    follow_redirect!
    assert_select ".toast--alert", /Votre profil est privé\u202F: les échanges sont fermés\./
  end

  test "a forged proposal to a private friend, or from a private player, is refused and reserves nothing" do
    sign_in @alice
    @bob.update_columns(visibility: "private")
    params = { friend: @bob.token, give: { "portal--s1" => "1" }, take: { "blue-depths--s1" => "1" } }

    post trades_path(locale: :fr), params: params
    assert_redirected_to trades_path(locale: :fr)
    follow_redirect!
    assert_select ".toast--alert", /Le profil de Lea est privé\u202F: échanges fermés\./

    @bob.update_columns(visibility: "public")
    @alice.update_columns(visibility: "private")
    post trades_path(locale: :fr), params: params
    assert_redirected_to trades_path(locale: :fr)
    follow_redirect!
    assert_select ".toast--alert", /Votre profil est privé\u202F: les échanges sont fermés\./
    assert_equal 0, trade_count
    assert_equal 0, holding(@alice, @portal).reserved
  end

  test "a draft with a friend already trading opens the draft, the open trades still listed" do
    from_lea
    propose(@alice, @bob, offer: { @soldier => 1 }, request: { @depths => 1 })
    sign_in @alice

    get new_trade_path(locale: :fr, friend: @bob.token)

    assert_response :success
    assert_select "#trade-board.trade-board--editing[data-trade-board-draft-key-value=?]", "#{@alice.token}:#{@bob.token}"
    assert_select ".trades-rail__trade", 2
    assert_select ".toast--alert", 0
  end

  test "sending a draft proposes the trade, reserves the offer and tells the board to forget the draft" do
    sign_in @alice

    post trades_path(locale: :fr), params: { friend: @bob.token, give: { "portal--s1" => "2" }, take: { "blue-depths--s1" => "1" } }

    trade = sole_trade
    assert_redirected_to trade_path(token: trade.token, locale: :fr)
    assert_equal [ @alice.id, @bob.id ], [ trade.proposer_id, trade.recipient_id ]
    assert_equal({ "offer" => [ [ @portal, 2 ] ], "request" => [ [ @depths, 1 ] ] },
      trade.items.group_by(&:side).transform_values { |items| items.map { [ it.card_season_id, it.quantity ] } })
    assert_equal 2, holding(@alice, @portal).reserved
    follow_redirect!
    assert_select ".toast", /Proposition envoyée.*Lea a 7 jours pour répondre\./m
    assert_select ".trade-chip--accent", "En attente"
    assert_select ".trade-board[data-trade-board-forget-value=?]", "#{@alice.token}:#{@bob.token}"
    assert_select ".trade-side--own .trade-card__quantity", /×2\/3/
  end

  test "sending a draft with only the friend's side proposes an open request: nothing reserved, left for the friend to choose" do
    sign_in @alice

    post trades_path(locale: :fr), params: { friend: @bob.token, take: { "blue-depths--s1" => "1" } }

    trade = sole_trade
    assert_redirected_to trade_path(token: trade.token, locale: :fr)
    assert_equal [ "request" ], trade.items.map(&:side)
    assert_equal [ 0, 0 ], [ holding(@alice, @portal).reserved, holding(@alice, @soldier).reserved ]
    follow_redirect!
    assert_select ".toast", /Proposition envoyée.*Lea a 7 jours pour choisir ce qui lui plaît en retour\./m
    assert_select ".trade-chip--accent", "En attente"
    assert_select ".trade-side--own" do
      assert_select ".trade-side__open", "À choisir par Lea"
      assert_select ".trade-side__count", 0
      assert_select ".trade-card", 0
    end
  end

  test "an open request waiting for the player offers no acceptance but invites to choose, then counter or decline" do
    trade = open_from_lea
    sign_in @alice

    get trade_path(token: trade.token, locale: :fr)

    assert_select ".trade-board" do
      assert_select ".trade-side--friend.trade-board__read-only .trade-side__open", "À vous de choisir"
      assert_select ".trade-side--friend.trade-board__read-only .trade-side__count", 0
      assert_select ".trade-side--own .trade-side__count", "1 carte"
      assert_select "form[action=?]", accept_trade_path(token: trade.token, locale: :fr), 0
      assert_select ".trade-board__decision.trade-board__read-only" do
        assert_select ".trade-board__open", "Lea vous laisse choisir. Prenez ce que vous voulez dans sa collection, puis renvoyez."
        assert_select "form[action=?] button", decline_trade_path(token: trade.token, locale: :fr), "Refuser"
      end
      assert_select ".trade-board__action-set.trade-board__read-only a[href=?]", counter_trade_path(token: trade.token, locale: :fr), "Contre-proposer"
    end
  end

  test "a declined open request is shown closed, without a side left to choose" do
    trade = open_from_lea
    sign_in @alice

    post decline_trade_path(token: trade.token, locale: :fr), params: revision(trade)
    follow_redirect!

    assert_select ".trade-chip--muted", "Clos"
    assert_select ".trade-side__open", 0
    assert_select ".trade-side--friend .trade-side__count", "0 carte"
    assert_no_match(/À vous de choisir|À choisir par/, response.body)
  end

  test "cancelling an open request says the friend has nothing left to choose" do
    trade = propose(@alice, @bob, offer: {}, request: { @depths => 1 })
    sign_in @alice

    post cancel_trade_path(token: trade.token, locale: :fr)
    follow_redirect!

    assert_select ".toast", /Proposition annulée.*Lea n'a plus rien à choisir\./m
    assert_select ".trade-side__open", 0
    assert_no_match(/Vos cartes ne sont plus réservées/, response.body)
  end

  test "a draft refused goes back to the draft with the reason; one to a stranger to the list" do
    sign_in @alice

    post trades_path(locale: :fr), params: { friend: @bob.token, give: { "portal--s1" => "1" } }
    assert_redirected_to new_trade_path(locale: :fr, friend: @bob.token)
    follow_redirect!
    assert_select ".trade-board__error[role=alert]", I18n.t("errors.game.invalid_request", locale: :fr)

    post trades_path(locale: :fr), params: { friend: @bob.token, give: { "portal--s1" => "9" }, take: { "blue-depths--s1" => "1" } }
    follow_redirect!
    assert_select ".toast--alert", /Exemplaires insuffisants/

    post trades_path(locale: :fr), params: { friend: "1" * 24, give: { "portal--s1" => "1" }, take: { "blue-depths--s1" => "1" } }
    assert_redirected_to trades_path(locale: :fr)
    assert_equal I18n.t("errors.game.not_friends", locale: :fr), flash[:alert]
    assert_equal 0, trade_count
  end

  test "someone else's trade, or an unknown token, is not found" do
    befriend(@bob, @carol)
    trade = propose(@bob, @carol, offer: { @depths => 1 }, request: { @depths => 1 })
    sign_in @alice

    get trade_path(token: trade.token, locale: :fr)
    assert_response :not_found
    post accept_trade_path(token: "1" * 24, locale: :fr)
    assert_response :not_found
  end

  test "a partner who deletes their account closes the trades with them: shown closed, the player's copies released" do
    yours = from_lea
    theirs = propose(@alice, @carol, offer: { @soldier => 1 }, request: { @depths => 1 })
    assert_equal 1, holding(@alice, @soldier).reserved
    Accounts::DeletePlayer.new.call(player: @bob).value!
    Accounts::DeletePlayer.new.call(player: @carol).value!
    sign_in @alice

    get trades_path(locale: :fr)
    assert_response :success
    assert_select ".trades-list:not(.trades-list--ended) .trade-row", 0
    assert_select ".trades-list--ended" do
      assert_select "h2.kicker", "Terminés"
      assert_select ".trade-row", 2
      assert_select ".trade-row__name", /Joueur sans nom/
      assert_select ".trade-row__status", text: /\AAnnulé/, count: 2
    end
    assert_select ".tab-bar__badge--alert", 0
    assert_equal 0, holding(@alice, @soldier).reserved

    [ yours, theirs ].each do |trade|
      get trade_path(token: trade.token, locale: :fr)
      assert_response :success
      assert_select ".trade-board__title", "Échange avec Joueur sans nom"
      assert_select ".trade-board__message", "Échange clos."
      assert_select ".trade-board__actions form, .trade-board__actions a", 0
    end
    get counter_trade_path(token: yours.token, locale: :fr)
    assert_redirected_to trade_path(token: yours.token, locale: :fr)
  end

  test "a player with no trade sees the empty line, pointing to the invite panel" do
    sign_in @alice

    get trades_path(locale: :fr)

    assert_select "section.trades.trades--lone-list .trades__list .trades-list .empty-state", /Aucun échange pour l'instant\./ do
      assert_select "a[href=?]", friends_path(locale: :fr, anchor: "friends-invite"), "Invitez un ami pour échanger des cartes."
    end
    assert_select "h2#trades-ongoing-heading", "En cours · 0"
    assert_select ".trades__content, .trades-list--ended", 0
    assert_select ".trade-board", 0
  end

  test "a side of the counter form with no copy left to place drops its lines and leaves the reason to the picker" do
    trade = from_lea
    holding(@alice, @portal).update!(reserved: 3)
    holding(@bob, @depths).update!(quantity: 0, reserved: 0)
    sign_in @alice

    get counter_trade_path(token: trade.token, locale: :fr)

    assert_response :success
    assert_select ".trade-side--editing li[data-key]", 0
    assert_select ".trade-side__none", 0
    assert_equal [ [ "portal--s1", 3, 3, 0 ] ], board_cards(:own).select { it.first == "portal--s1" }.map { it.first(4) }
    assert_not_includes board_cards(:friend).map(&:first), "blue-depths--s1"

    holding(@alice, @portal).update!(quantity: 0, reserved: 0)
    get counter_trade_path(token: trade.token, locale: :fr)
    assert_not_includes board_cards(:own).map(&:first), "portal--s1"
  end

  test "the answers are limited to 20 a minute" do
    trade = from_lea
    sign_in @alice

    with_counting_rate_limit(TradesController) do
      21.times { post decline_trade_path(token: trade.token, locale: :fr), params: revision(trade) }
    end

    assert_redirected_to trades_path(locale: :fr)
    assert_equal I18n.t("trades.throttled", locale: :fr), flash[:alert]
  end

  test "sending drafts is limited with the answers" do
    sign_in @alice

    with_counting_rate_limit(TradesController) do
      21.times { post trades_path(locale: :fr), params: { friend: @bob.token } }
    end

    assert_redirected_to trades_path(locale: :fr)
    assert_equal I18n.t("trades.throttled", locale: :fr), flash[:alert]
  end

  test "card faces are limited to 120 requests a minute, apart from the answers" do
    sign_in @alice

    with_counting_rate_limit(TradesController) do
      120.times { get faces_trades_path(locale: :fr, keys: [ "portal--s1" ]) }
      assert_response :success
      get faces_trades_path(locale: :fr, keys: [ "portal--s1" ])
      assert_response :too_many_requests

      post trades_path(locale: :fr), params: { friend: @bob.token }
      assert_not_equal I18n.t("trades.throttled", locale: :fr), flash[:alert]
    end
  end

  test "an accepted trade that completes goals of both players toasts the accepting player's alone" do
    roguelike = insert_set_row!(season_id: catalog_seasons(:one).id, kind: "theme", key: "roguelike", params: { "theme" => "roguelike" })
    insert_set_memberships!([ { set_id: roguelike, card_season_id: @depths, position: 1 } ])
    Game::AddGoal.new.call(player: @alice, kind: "theme", key: "roguelike").value!
    Game::AddGoal.new.call(player: @bob, kind: "studio", key: "valve").value!
    trade = from_lea
    sign_in @alice

    post accept_trade_path(token: trade.token, locale: :fr), params: revision(trade)
    follow_redirect!

    assert_select "#toasts .toast", /Objectif atteint.*Roguelike/m
    assert_select "#toasts .toast", text: /Valve/, count: 0
    assert_equal [ 0, 0 ], [ goal_count(@alice), goal_count(@bob) ]
  end

  def goal_on(*card_season_ids)
    card_ids = Catalog::CardSeasonFacts.call.where(id: card_season_ids).pluck(:card_id)
    card_ids += Catalog::CardSeasonFacts.call.where(id: unheld_cards(3 - card_ids.size)).pluck(:card_id) if card_ids.size < 3
    name = "Objectif #{goal_count(@alice) + 1}"
    Game::AddGoal.new.call(player: @alice, custom_set: create_custom_set(@alice, name:, card_ids:).token).value!
  end

  def suggest_from_lea
    @hills = catalog_card_seasons(:uncommon_card_one).id
    goal_on(@soldier, @hills, @depths)
    hold(@bob, @hills, 2)
  end

  def new_friend(steam_id)
    create_player(steam_id:).tap { befriend(@alice, it) }
  end

  def count_queries(&request)
    ActiveRecord::Base.connection.clear_query_cache
    queries = 0
    counter = ->(*, payload) { queries += 1 unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &request)
    queries
  end

  test "SUGGESTIONS names the one friend sparing the goal's missing games above the friends, one link per suggestion to the prefilled board" do
    suggest_from_lea
    dave = new_friend("76561197960299001")
    erin = new_friend("76561197960299002")
    hold(dave, @hills, 2, reserved: 1)
    hold(erin, @hills, 2)
    erin.update_columns(visibility: "private")
    propose(@alice, @carol, offer: { @soldier => 1 }, request: { @depths => 1 })
    sign_in @alice

    get new_trade_path(locale: :fr)

    assert_response :success
    chooser = css_select(".trades__chooser").sole
    assert_equal %w[trade-suggestions trade-chooser], chooser.element_children.map { it["class"].split[1] }
    assert_select "section.panel.trade-suggestions[aria-labelledby='trade-suggestions-heading'][data-controller='trade-suggestions']" do
      assert_select "h2#trade-suggestions-heading.kicker", "Suggestions"
      assert_select ".trades-panel-head__count", "1"
    end
    row = css_select(".trade-suggestion").sole
    opener = row.at_css("a.trade-suggestion__opener")
    presence = row.at_css(".friends__presence").text.strip
    assert_equal "Suggestion de Lea\u202F: Profondeurs bleues (objectif 1\u202F: Objectif 1), Collines vertes (objectif 1\u202F: Objectif 1), " \
      "Lea choisit en retour. #{presence}.", opener["aria-label"]
    assert_equal new_trade_path(locale: :fr, friend: @bob.token, take: %w[blue-depths--s1 green-hills--s1]), opener["href"]
    assert_equal opener, row.element_children.sole
    assert_equal "Lea", row.at_css(".trade-suggestion__name").text.strip
    %w[who deal marks].each { assert_equal "true", row.at_css(".trade-suggestion__#{it}")["aria-hidden"] }
    deal = row.at_css(".trade-suggestion__deal")
    assert_equal [ 2, 1 ], [ deal.css(".trade-suggestion__thumb .card.card--s").size, deal.css(".trade-suggestion__open").size ]
    assert_equal [ [ "1", "×2" ] ], row.css(".trade-suggestion__mark").map { [ it.at_css(".goal-bookmark").text.strip, it.at_css(".trade-suggestion__count")&.text ] }
    assert row.at_css(".chevron-icon"), "the row ends with the chevron"
    assert_select ".trades-rail__new[aria-label=?] .trades-pill[aria-hidden=true]", "Nouvel échange, 1 suggestion", text: "1"
    assert_no_match(/card_season_id|style=|#{@bob.id}\b/, chooser.to_html.gsub(/value="[^"]*"/, ""))
  end

  test "only the new trade lists the suggestions, every screen counts them on its new trade; none for a private player or without a spare" do
    suggest_from_lea
    trade = from_lea
    reserve_one_copy!([ @carol ])
    sign_in @alice

    get new_trade_path(locale: :fr)
    assert_select ".trade-suggestions .trade-suggestion", 1
    [ trades_path(locale: :fr), trade_path(locale: :fr, token: trade.token), new_trade_path(locale: :fr, friend: @carol.token),
      counter_trade_path(locale: :fr, token: trade.token) ].each do |path|
      get path
      assert_select ".trade-suggestions", { count: 0 }, path
      assert_select ".trades-rail__new .trades-pill", { text: "1" }, path
    end

    hold_back_every_copy!([ @bob, @carol ])
    get new_trade_path(locale: :fr)
    assert_select ".trade-suggestions", 0
    assert_select ".trades-rail__new[aria-label='Nouvel échange'] .trades-pill", 0

    unreserve_copies!(@bob, @hills)
    reserve_one_copy!([ @bob ], @depths)
    @alice.update_columns(visibility: "private")
    get new_trade_path(locale: :fr)
    assert_select ".trade-suggestions", 0
  end

  test "the new trade costs the same queries with one friend's suggestion or three" do
    suggest_from_lea
    portal = catalog_card_seasons(:portal_one).id
    crown = catalog_card_seasons(:legendary_card_one).id
    goal_on(@soldier, crown)
    sign_in @alice
    one = count_queries { get new_trade_path(locale: :fr) }
    assert_select ".trade-suggestion", 1

    delete_holdings!(@alice, portal)
    goal_on(@soldier, portal)
    hold(@carol, crown, 2)
    hold(new_friend("76561197960299003"), portal, 2)

    assert_equal one, count_queries { get new_trade_path(locale: :fr) }
    assert_select ".trade-suggestion", 3
  end

  test "the list costs the same queries with one trade's thread or two" do
    threads = [ from_lea, propose(@alice, @carol, offer: { @soldier => 1 }, request: { @depths => 1 }) ]
    sign_in @alice
    Game::Conversations::PostMessage.new.call(player: @bob, trade_token: threads.first.token, body: "Hello").value!
    one = count_queries { get trades_path(locale: :fr) }

    Game::Conversations::PostMessage.new.call(player: @carol, trade_token: threads.last.token, body: "Hi").value!
    Game::Conversations::PostMessage.new.call(player: @alice, trade_token: threads.last.token, body: "Hey").value!

    assert_equal one, count_queries { get trades_path(locale: :fr) }
    assert_select ".trade-row__last", "Vous\u202F: Hey"
  end

  test "a suggestion opened on the board: the friend's cards placed, the player's side empty, no draft touched" do
    suggest_from_lea
    sign_in @alice

    assert_no_difference -> { trade_count } do
      get new_trade_path(locale: :fr, friend: @bob.token, take: %w[blue-depths--s1 green-hills--s1])
    end

    assert_response :success
    root = css_select("#trade-board").sole
    assert_equal [ "true", "heading", "#{@alice.token}:#{@bob.token}" ],
      %w[prefilled focus draft-key].map { root["data-trade-board-#{it}-value"] }
    assert_equal [ [ "friend", "blue-depths--s1", 1 ], [ "friend", "green-hills--s1", 1 ] ], board_lines
    assert_equal %w[blue-depths--s1 green-hills--s1], css_select(".trade-side--friend.trade-side--editing li[data-key]").map { it["data-key"] }
    assert_select ".trade-side--friend.trade-side--editing input[type=hidden][form='trade-draft-form'][name='take[blue-depths--s1]'][value='1']"
    assert_select ".trade-side--own.trade-side--editing li[data-key]", 0
    assert_select ".trade-side--own .trade-side__help:not([hidden])"
    assert_equal %w[blue-depths--s1 green-hills--s1], css_select("template[data-trade-board-target='face']").map { it["data-key"] }.sort
    assert_select ".trade-suggestion", 0
    assert_select "[style]", 0
  end

  test "a crafted prefill ignores the cards its holder lacks and unknown keys" do
    suggest_from_lea
    sign_in @alice

    get new_trade_path(locale: :fr, friend: @bob.token, take: %w[blue-depths--s1 portal--s1 nope--s1 green-hills], give: %w[portal--s1 golden-crown--s1])

    assert_equal [ [ "friend", "blue-depths--s1", 1 ], [ "own", "portal--s1", 1 ] ], board_lines

    get new_trade_path(locale: :fr, friend: @bob.token, take: { "blue-depths--s1" => "1" })
    assert_response :success
    assert_empty board_lines

    get new_trade_path(locale: :fr, friend: @bob.token)
    assert_nil css_select("#trade-board").sole["data-trade-board-prefilled-value"]
  end

  test "the boards the trade board's tests are mounted on: a draft, a received trade and a counter" do
    travel_to Time.utc(2026, 6, 1, 12)
    sign_in @alice
    get new_trade_path(locale: :en, friend: @bob.token)
    assert_html_fixture "trade_board_draft", "#trade-board"

    trade = from_lea
    get trade_path(token: trade.token, locale: :en)
    assert_html_fixture "trade_board_received", "#trade-board"

    get counter_trade_path(token: trade.token, locale: :en)
    assert_html_fixture "trade_board_counter", "#trade-board"
  end

  test "the suggestions and the answered board the browser tests are mounted on" do
    travel_to Time.utc(2026, 6, 1, 12)
    suggest_from_lea
    sign_in @alice
    get new_trade_path(locale: :en)
    assert_html_fixture "trade_suggestions", ".trade-suggestions"

    trade = from_lea
    Game::DeclineTrade.new.call(player: @alice, trade_id: trade.id, revision: trade_revision(trade.id)).value!
    sign_in @bob
    get trade_path(token: trade.token, locale: :en)
    assert_html_fixture "trade_seen_beacon", "[data-controller~=beacon]"
  end

  test "the board a suggestion opens is the one the trade board's tests are mounted on" do
    suggest_from_lea
    sign_in @alice

    get new_trade_path(locale: :en, friend: @bob.token, take: %w[blue-depths--s1 green-hills--s1])

    assert_html_fixture "trade_board_prefilled", "#trade-board"
  end
end
