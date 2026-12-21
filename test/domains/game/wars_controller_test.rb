require "test_helper"
require_relative "../../support/steam_sign_in"
require_relative "../../../app/domains/game/test/support/game_packs"
require_relative "../../../app/domains/game/test/support/squad_wars"
require_relative "../../../app/domains/game/test/support/friendships"
require_relative "../../../app/domains/market/test/support/market_ledger_sales"

class WarsControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include GamePacks
  include SquadWars
  include MarketLedgerSales
  include Friendships

  setup do
    build_war
    travel_to @monday + 4.days + 2.hours
    finish_lanes_war_duel(@ours.first, @theirs.first)
    finish_lanes_war_duel(@ours.last, @theirs.last)
    finish_lanes_war_duel(@theirs.first, @ours.last)
    open_capsules!(@ours.first, 2, on: @monday + 1.day)
    open_capsules!(@theirs.last, 5, on: @monday + 2.days)
    ledger_sale!(@ours.first, @theirs.last, 30, at: @monday + 1.day)
    ledger_sale!(@theirs.first, accounts_players(:moderator), 10, at: @monday + 1.day)
    travel_to @monday + 4.days + 2.hours
  end

  test "the war screen reads the three fronts, the countdown and each roster's counters" do
    sign_in(@ours.first)

    get war_path(locale: :fr)

    assert_response :success
    assert_select "h1.visually-hidden", "Guerre : Escouade 0 contre Escouade 1"
    assert_select ".war__time", "FIN DANS 2 J"
    assert_select ".war__faceoff .war-overall__figure", /57[[:space:]]?%/
    assert_select ".war__front", 3
    assert_select "[aria-labelledby=war-front-capsules] .war-bar__ours", 2
    assert_select "[aria-labelledby=war-front-capsules] .war-bar__theirs", 5
    assert_select ".war__front-state", text: "GAGNÉ", count: 2
    assert_select ".war__front-state", text: "PERDU", count: 1
    assert_select ".war__front-score", text: "2 – 1"
    assert_select ".war__front-score", text: "2 – 5"
    assert_select ".war__front-score", text: "30 – 10"
    assert_select ".war__front .visually-hidden", "Duels, gagné : votre escouade 2, Escouade 1 1"
    assert_select ".war__roster--ours table tbody tr", 2
    assert_select ".war__roster--theirs table tbody tr", 2
    assert_select ".war__roster--ours table caption", "Votre escouade, 2 membres"
    assert_select ".war__roster--ours table tbody tr:first-child td", text: "1"
    assert_select ".war__roster--ours .war-roster__role", "Chef d'escouade"
    assert_select ".war__roster--ours table tbody tr:first-child td:nth-of-type(3)", "30"
    assert_select "input[name=war-roster][value=theirs][checked]"
    assert_select ".war__squad-name a.player-name--linked", 2
    assert_select ".war__squad-name a[href=?]", squad_path(locale: :fr, token: @their_side.squad.token), "Escouade 1"
    assert_select ".war__history .duel-lobby__heading", "Duels de la guerre"
    assert_select ".war__history .duel-history__row", 3
    assert_select ".war-roster__record", 0
    assert_select "[style]", 0
  end

  test "a war whose window ended reads settling" do
    travel_to @monday + 7.days + 1.hour
    sign_in(@ours.first)

    get war_path(locale: :fr)

    assert_select ".war__time", "DÉCOMPTE"
  end

  test "the Pont's panel is one link to the war, with the average and no front" do
    sign_in(@ours.first)

    get home_path(locale: :fr)

    assert_select "a.war-panel[href=?]", war_path(locale: :fr) do
      assert_select ".hub-section-title", "GUERRE"
      assert_select ".war-panel__time", "FIN DANS 2 J"
      assert_select ".war-panel__name", "Escouade 1"
      assert_select ".war-overall__figure", /57[[:space:]]?%/
      assert_select ".war-front__score", 0
      assert_select ".war-panel a, .war-panel button", 0
    end
  end

  test "the Pont's panel recruits a player with no squad, their friend's squad first" do
    player = accounts_players(:player)
    make_friends(player, @theirs.first)
    sign_in(player)

    get home_path(locale: :fr)

    assert_select ".war-panel" do
      assert_select ".war-panel__time", 0
      assert_select ".war-front", 0
      assert_equal [ "Escouade 1", "Escouade 0" ], css_select(".squads__row .squads__name").map(&:text)
      assert_select ".squads__row:first-child svg.crest.crest--size-32[aria-hidden=true]"
      assert_select ".squads__row:first-child .squads__facts", "Squad 1 member 1 en fait partie · 2 / 5 membres"
      assert_select ".squads__row:last-child .squads__facts", "2 / 5 membres · 0 victoire"
      squad = Game::SquadMembership.squad_of(@theirs.first)
      assert_select "form[action=?][method=post] button.button--secondary.button--small[aria-label='Rejoindre Escouade 1']", squad_join_path(locale: :fr, token: squad.token), "Rejoindre"
      assert_select ".war-panel__links a.button--link[href=?]", squads_path(locale: :fr), "Toutes les escouades"
      assert_select ".war-panel__links a.button--link[href=?]", squads_path(locale: :fr, found: 1), "Créer une escouade"
      assert_select "dialog#squad-founding-sheet", false
    end
    get war_path(locale: :fr)
    assert_redirected_to squads_path(locale: :fr)
  end

  def set_war_squads_visibility(visibility)
    [ @ours.first, @theirs.first ].each { Game::Squads::SetSquadVisibility.new.call(player: it, visibility:).value! }
  end

  test "the Pont's recruiting panel says so when no squad is open, and a private profile's join is disabled with its reason" do
    set_war_squads_visibility("private")
    sign_in(accounts_players(:player))

    get home_path(locale: :fr)
    assert_select ".war-panel .empty-state__line", "Aucune escouade ouverte pour l'instant."

    set_war_squads_visibility("public")
    accounts_players(:player).update!(visibility: :private)
    get home_path(locale: :fr)
    assert_select ".war-panel button.button--secondary[aria-disabled=true][aria-describedby=war-panel-private-line]", 2
    assert_select ".war-panel p#war-panel-private-line", /Votre profil est privé/
  end

  test "an unpaired squad reads its reason on the Pont and the squad page and the war screen opens the squad" do
    squad = Game::SquadMembership.squad_of(@ours.first)
    settle_wars!
    sit_out!(squad, "ineligible")
    sign_in(@ours.first)

    get home_path(locale: :fr)
    assert_select ".war-panel__quiet", "Il faut 2 membres actifs pour être appariée."
    assert_select "a.war-panel[href=?]", squad_path(locale: :fr, token: squad.token)

    get squad_path(locale: :fr, token: squad.token)
    assert_select ".squad__war-note", "Il faut 2 membres actifs pour être appariée."
    assert_select ".war-roster__table tbody td", text: "0", minimum: 6

    get war_path(locale: :fr)
    assert_redirected_to squad_path(locale: :fr, token: squad.token)
  end

  test "an unpaired squad without a recorded reason reads no opponent" do
    settle_wars!
    sign_in(@ours.first)

    get home_path(locale: :fr)

    assert_select ".war-panel__quiet", "Pas d'adversaire cette semaine"
  end

  test "the squad page counters equal the war screen's and an outsider sees members without counters" do
    squad = Game::SquadMembership.squad_of(@ours.first)
    sign_in(@ours.first)

    get squad_path(locale: :fr, token: squad.token)

    assert_select ".squad__war-link a[href=?]", war_path(locale: :fr)
    assert_select ".war-roster__table tbody tr:first-child td", text: "1"
    assert_select ".war-roster__table tbody tr:first-child td:nth-of-type(3)", "30"
    assert_select ".war-roster__table th[scope=col] .visually-hidden", text: "Duels gagnés"

    sign_in(accounts_players(:player))
    get squad_path(locale: :fr, token: squad.token)

    assert_select ".war-roster__table", 0
    assert_select ".squad__war-link", 0
    assert_select ".war-roster__member", 2
    assert_select ".war-roster__counter", 0
  end

  test "an opponent with a friends-only profile has no link and the default avatar" do
    force_visibility(@theirs.first, :friends_only)
    force_visibility(@theirs.last, :public)
    sign_in(@ours.first)

    get war_path(locale: :fr)

    assert_select ".war__roster--theirs a[href*='/brothers/']", 2
    assert_select ".war__roster--theirs .war-roster__member:first-child .player-name--linked", 0
  end

  test "the war lists every finished duel, a page at a time, the viewer's squad on the left" do
    watched = finish_lanes_war_duel(@theirs.first, @ours.last, at: @monday + 2.days)
    played = 10.times.map { finish_lanes_war_duel(@ours.first, @theirs.first) }
    sign_in(@ours.first)

    get war_path(locale: :fr)

    assert_select ".war__history .duel-lobby__heading", "Duels de la guerre"
    assert_select ".war__history .duel-history__row", 10
    assert_select ".war__history .duel-history__item:first-child a[href=?]", war_duel_path(locale: :fr, token: watched.token) do
      assert_select ".war-duel-score[data-outcome=loss] .war-duel-score__player:first-child", text: /#{@ours.last.persona_name}/
    end
    assert_select ".war__history a[href=?]", duel_path(locale: :fr, token: played.last.token)

    get war_path(locale: :fr, page: 2)

    assert_select ".war__history .duel-history__row", 4
  end
end
