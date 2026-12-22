require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/lanes_duels"
require_relative "../support/holdings"
require_relative "../support/html_fixtures"
require_relative "../../app/domains/game/test/support/lanes_scores"

class LanesDuelPagesTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include LanesScores
  include LanesDuels
  include Holdings
  include HtmlFixtures
  include ActionCable::TestHelper

  setup do
    befriended_with_decks
    @lea.update!(persona_name: "Lea")
    @hugo.update!(persona_name: "Hugo")
  end

  def visit_as(player, path)
    sign_in(player)
    get path
  end

  def accept(duel) = Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!

  def trade_challenge
    mine = catalog_card_seasons(:portal_one).id
    theirs = catalog_card_seasons(:rare_card_one).id
    hold(@lea, mine, 3)
    hold(@hugo, theirs, 2)
    go_offline(@lea)
    @trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { theirs => 1 }, request: { mine => 2 }).value!
    Game::ChallengeFromTrade.new.call(player: @lea, trade_id: @trade.id, days: 3).value!
  end

  test "a player with no seat is refused a lanes duel" do
    duel = duel_of(:lanes)

    visit_as(accounts_players(:administrator), duel_path(token: duel.token, locale: :en))

    assert_response :forbidden
    assert_no_draw_order(response.body, duel)
  end

  def started(opponent_attack: 1) = rigged_lanes_duel(challenger: [ 10, 1 ], opponent: [ opponent_attack, 3 ])

  def watched(duel)
    [ @lea, @hugo ].each { |player| Game::SeeDuelTurns.new.call(player:, token: duel.token, turn: 4).value! }
  end

  def open_board(player, duel)
    visit_as(player, duel_path(token: duel.token, locale: :en))
    assert_response :success
    assert_select "#duel-board"
    assert_select "[style]", 0
    assert_no_draw_order(response.body, duel)
  end

  def figures = css_select(".lanes-lane__figure").map { it.text.strip }

  def scores = css_select(".lanes-score__value").map { it.text.strip }

  def lit(side) = css_select(".lanes-score__half--#{side} .is-lit").size

  def cards_by_lane(side) = css_select(".lanes-lane__side--#{side}").map { it.css(".card").size }

  test "at turn 1 each seat reads the empty board, its own hand and nothing of the other's" do
    duel = started(opponent_attack: 7)

    { @lea => [ "Hugo", "10", "2" ], @hugo => [ "Lea", "7", "6" ] }.each do |player, (name, attack, defence)|
      open_board(player, duel)

      assert_select "h1", text: "Duel against #{name}", count: 1
      assert_select ".lanes-board__header .beta-tag", "BETA"
      assert_select ".beta-banner", 0
      assert_select ".lanes-board__turn > [aria-hidden=true]", "Turn 1 / 4"
      assert_select ".lanes-lane", 3
      assert_select ".lanes-lane[role=group][aria-label='Left lane: you 0, #{name} 0 this turn']"
      assert_select ".lanes-lane__figure--even", 3
      assert_equal [ %w[0 0 0], %w[0 0], 0, 0 ], [ figures, scores, lit(:mine), lit(:theirs) ]
      assert_select ".lanes-lane .card", 0
      assert_select ".lanes-player__hand[aria-label='Your hand'] [data-duel-lanes-target=card] > .duel-face", 4
      assert_select ".lanes-player__hand [data-duel-lanes-target=card] .card__cost", 4
      assert_equal [ [ attack ] * 4, [ defence ] * 4 ], %w[attack defence].map { |value| css_select("[data-duel-lanes-target=card] .card__duel-value--#{value} .card__duel-number").map(&:text) }
      assert_select ".card__duel-value--worn", 0
      assert_select ".lanes-player__budget > [aria-hidden=true]", "BUDGET 0 / 20"
      assert_select ".lanes-player__reveal[aria-disabled=true]", "REVEAL"
      assert_select ".lanes-player__pile", "DRAW PILE 4"
    end
  end

  test "after a revealed turn each seat has its own cards at the foot, signed figures, scores, wear and no card out" do
    duel = started
    play_lanes_turn(duel, challenger: [ [ 0, 1 ], [ 1, 2 ] ], opponent: [ [ 0, 1 ] ])
    watched(duel)

    open_board(@lea, duel)
    assert_equal [ [ 1, 1, 0 ], [ 0, 0, 0 ] ], [ cards_by_lane(:mine), cards_by_lane(:theirs) ]
    assert_equal [ [ "+10", "+10", "0" ], [ "0", "14" ] ], [ figures, scores ]
    assert_equal [ 14, 0 ], [ lit(:mine), lit(:theirs) ]
    assert_select ".lanes-lane__figure--ahead", 2
    assert_select ".lanes-lane[aria-label='Left lane: you plus 10, Hugo 0 this turn']"
    assert_select ".lanes-lane__side--mine .card__duel-value--worn", 1 do
      assert_select ".card__duel-worn"
      assert_select ".visually-hidden", "DEF 1 of 2"
    end
    assert_select ".lanes-player__turn .lanes-player__budget > [aria-hidden=true]", "BUDGET 0 / 20"
    assert_select ".lanes-player__hand [data-duel-lanes-target=card] .card", 4
    assert_select ".lanes-lane .card", 2

    assert_html_fixture "lanes_board", "#duel-board"

    open_board(@hugo, duel)
    assert_equal [ [ 0, 0, 0 ], [ 1, 1, 0 ] ], [ cards_by_lane(:mine), cards_by_lane(:theirs) ]
    assert_equal [ [ "−10", "−10", "0" ], [ "14", "0" ] ], [ figures, scores ]
    assert_equal [ 0, 14 ], [ lit(:mine), lit(:theirs) ]
    assert_select ".lanes-lane__figure--behind", 2
  end

  def rig(duel, role, values)
    duel[:"#{role}_cards"] = duel.snapshot(role).map.with_index { |card, index| card.merge(%i[attack defence].zip(values.fetch(index)).to_h) }
  end

  def second_turn
    duel = started
    rig(duel, :challenger, [ [ 1, 1 ], [ 1, 1 ], [ 1, 1 ], [ 5, 2 ], [ 6, 2 ], [ 9, 3 ], [ 1, 1 ], [ 1, 1 ] ])
    rig(duel, :opponent, [ [ 4, 3 ] ] * 8)
    duel.save!
    play_lanes_turn(duel, challenger: [ [ 0, 1 ], [ 1, 1 ], [ 2, 1 ] ], opponent: [ [ 0, 2 ] ])
    watched(duel)
    duel
  end

  test "a turn to lay out carries the figures, the words and the form the script works with" do
    duel = second_turn

    open_board(@lea, duel)

    assert_select "#duel-board[data-controller=duel-lanes][data-move-number][data-turn='2'][data-duel-lanes-budget-value='20'][data-duel-lanes-most-cards-value='3'][data-duel-lanes-lane-places-value='3']"
    assert_select ".lanes-lane[data-lane='1'][data-count='3'][data-mine-attack='3']"
    assert_select ".lanes-lane[data-lane='2'][data-theirs-attack='4'][data-theirs-defence]"
    assert_select ".lanes-player__hand[role=toolbar] button[aria-pressed=false]", 4
    assert_select ".lanes-player__hand button[tabindex='0']", 1
    assert_select ".lanes-player__hand button[aria-label*=', ATK 5, DEF 4, cost 7']", 1
    assert_select ".lanes-player__hand template[data-duel-lanes-target=laid]", 4
    assert_select ".lanes-board__targets[role=toolbar][aria-label=Lanes][hidden] button", 3
    assert_select "form[action='#{duel_placements_path(token: duel.token, locale: :en)}'][hidden] input[name=turn][value='2']"
    assert_select ".lanes-score__notice[role=status]", ""
    assert_select ".lanes-player__reveal[aria-disabled=true][aria-describedby=lanes-reveal-nothing]", "REVEAL"
    assert_html_fixture "lanes_board_turn", "#duel-board"

    get duel_path(token: duel.token, locale: :fr)
    assert_select ".lanes-score__notice[data-three=?]", "Trois cartes par tour : reprenez une carte posée."
    assert_select ".lanes-score__notice[data-over-one=?]", "Budget dépassé : il reste %n% point ce tour."
    assert_select ".lanes-board__targets[aria-label=Colonnes] button[aria-label=?]", "Colonne gauche, pleine"
  end

  test "a committed seat's board holds nothing to lay out" do
    duel = second_turn
    post_placement(@lea, duel, [ [ 3, 3 ], [ 4, 2 ] ], turn: 2)

    open_board(@lea, duel)

    assert_select ".lanes-board__targets, .lanes-player__hand button[aria-pressed], template[data-duel-lanes-target=laid], form[data-duel-lanes-target=form]", 0
    assert_select ".lanes-player__hand button[aria-disabled=true]", 2
    assert_select ".lanes-card--committed button[data-card-key]", 2
    assert_select ".lanes-player__reveal[aria-describedby=lanes-reveal-waiting]", "READY"
    assert_select "#lanes-reveal-waiting", "Cards placed, waiting for Hugo"
    assert_html_fixture "lanes_board_ready", "#duel-board"
  end

  test "a lead of more than thirty fills the bar's side" do
    duel = started
    play_lanes_turn(duel, challenger: [ [ 0, 1 ], [ 1, 2 ] ], opponent: [ [ 0, 1 ] ])
    play_lanes_turn(duel, opponent: [ [ 1, 3 ] ])

    open_board(@lea, duel)

    assert_operator scores.last.to_i, :>, 30
    assert_equal [ 30, 0 ], [ lit(:mine), lit(:theirs) ]
  end

  test "an emptied draw pile says so and keeps four places in the hand" do
    duel = started
    play_lanes_turn(duel, challenger: [ [ 0, 1 ], [ 1, 2 ] ], opponent: [ [ 0, 1 ] ])
    play_lanes_turn(duel, challenger: [ [ 2, 3 ], [ 3, 3 ] ], opponent: [ [ 1, 3 ] ])
    play_lanes_turn(duel, challenger: [ [ 4, 1 ] ], opponent: [ [ 2, 2 ] ])

    open_board(@lea, duel)

    assert_select ".lanes-player__pile", "Draw pile empty"
    assert_select ".lanes-player__cards > li", 4
    assert_select ".lanes-player__hand .lanes-card--empty[aria-hidden=true]", 1
  end

  test "the board speaks French" do
    duel = started

    visit_as(@lea, duel_path(token: duel.token, locale: :fr))

    assert_select "h1", "Duel contre Hugo"
    assert_select ".lanes-board__turn > [aria-hidden=true]", "Tour 1 / 4"
    assert_select ".lanes-lane[aria-label='Colonne gauche : vous 0, Hugo 0 ce tour']"
    assert_select ".lanes-player__pile", "PIOCHE 4"
    assert_select ".lanes-player__reveal", "RÉVÉLER"
    assert_select ".lanes-score__name", "Vous"
  end

  def opposing = css_select(".lanes-opponent__card").map { it["aria-label"] }

  def pile_titles = css_select(".lanes-player > .lanes-player__draw .lanes-player__drawn-title").map(&:text)

  def journal_rows = css_select(".lanes-board > .lanes-journal .lanes-journal__row .visually-hidden").map(&:text)

  def season_of(duel, role, index) = duel.snapshot(role).fetch(index)[:card_season_id]

  test "the other hand reads the same before and after the other seat commits" do
    duel = started

    open_board(@hugo, duel)
    before = opposing
    assert_select ".lanes-opponent h2", "Lea's hand"
    assert_select "ul.lanes-opponent__cards[aria-labelledby=lanes-opponent-title] button.lanes-opponent__card img[alt='']", 4
    assert_match(/, ATK 10, DEF 2, cost \d+\z/, before.first)

    post_placement(@lea, duel, [ [ 0, 1 ] ])
    open_board(@hugo, duel)

    assert_equal before, opposing
    assert_select "[title]", 0
  end

  test "the draw pile is listed by title under its count, the other pile nowhere" do
    duel = started

    open_board(@lea, duel)

    assert_select ".lanes-player__pile", "DRAW PILE 4"
    assert_select ".lanes-player > .lanes-player__draw img[alt=''][loading=lazy]", 4
    assert_equal pile_titles.sort, pile_titles
    assert_equal 4, pile_titles.size
    assert_select ".lanes-player > .lanes-player__draw", 1
  end

  test "at turn 1 the journal holds its heading only" do
    duel = started

    open_board(@lea, duel)

    assert_select ".lanes-journal__head", text: /YOU\s+LOG\s+Hugo/
    assert_select ".lanes-journal ol", 0
  end

  test "the journal has one row a revealed turn, newest first, with its sentence" do
    duel = started
    play_lanes_turn(duel, challenger: [ [ 0, 1 ], [ 1, 2 ] ], opponent: [ [ 0, 1 ] ])
    play_lanes_turn(duel, opponent: [ [ 1, 3 ] ])
    watched(duel)

    open_board(@lea, duel)

    assert_select ".lanes-board > .lanes-journal ol.lanes-journal__rows li", 2
    assert_equal %w[2 1], css_select(".lanes-board > .lanes-journal .lanes-journal__row").map { it["data-turn"] }
    assert_match(/\ATurn 2: you place nothing, plus \d+; Hugo places .+, plus \d+\.\z/, journal_rows.first)
    assert_match(/\ATurn 1: you place .+ and .+, plus \d+; Hugo places .+, 0\.\z/, journal_rows.last)
    assert_select ".lanes-board > .lanes-journal .lanes-journal__row:last-child img[alt='']", 3

    get duel_path(token: duel.token, locale: :fr)
    assert_match(/\ATour 2\u202F: vous ne posez rien, plus \d+\u202F; Hugo pose .+, plus \d+\.\z/, journal_rows.first)
  end

  test "each card of a lane and of the other hand has its details, a worn card both its defences" do
    duel = revealed
    watched(duel)
    give_review_figures(season_of(duel, :challenger, 0), count: 1234, positive_percent: 87)
    give_review_figures(season_of(duel, :challenger, 1), count: nil)

    open_board(@lea, duel)

    keys = css_select("button[data-card-key]").map { it["data-card-key"] }
    templates = css_select("template[data-duel-lanes-target=details]")
    assert_equal keys.sort, templates.map { it["data-key"] }.sort
    assert keys.any? { it.start_with?("theirs:") }
    assert_select ".lanes-lane__side--mine button[data-card-key='mine:0'][aria-label*='DEF 1 of 2']"
    assert_select "template[data-key='mine:0']" do
      assert_select ".card--m"
      assert_select "dt", "DEF at the start"
      assert_select ".lanes-details__reviews", "1,234 Steam reviews"
      assert_select ".lanes-details__reviews", "87% positive"
    end
    assert_select "template[data-key='mine:1'] .lanes-details__reviews", 0
    assert_select "#lanes-card-sheet"
    assert_select "#duel-board #lanes-card-sheet", 0
    assert_html_fixture "lanes_card_sheet", "#lanes-card-sheet"
  end

  def place(player, duel, turn, card, lane)
    result = Game::PlaceCards.new.call(player:, token: duel.token, turn:, cards: [ { card:, lane: } ])
    assert_predicate result, :success?, result.inspect
  end

  # One card a turn each, in the same lanes, until the fourth turn ends the duel.
  def play_out(duel)
    [ 1, 2, 3, 1 ].each.with_index do |lane, index|
      place(@lea, duel, index + 1, index, lane)
      place(@hugo, duel, index + 1, index, lane)
    end
    Game::DuelByToken.call(duel.token)
  end

  def won_duel = play_out(started)

  def result_text = css_select(".lanes-result").text.squish

  def final_scores = css_select(".lanes-result__figure").map { it.text.to_i }

  test "a lanes duel won on points reads the outcome, mirrored scores, the capsule, the head-to-head and its turns" do
    duel = won_duel
    watched(duel)

    open_board(@lea, duel)
    mine, theirs = final_scores
    assert_operator mine, :>, theirs
    assert_select "#duel-board[data-result=shown]"
    assert_select ".lanes-board__table, .lanes-player, .lanes-score, .lanes-journal, .lanes-opponent", 0
    assert_select "h1", "Duel against Hugo"
    assert_select "#lanes-result-heading[tabindex='-1'] .visually-hidden", "Win against Hugo on points, #{mine} to #{theirs}"
    assert_select "#lanes-result-heading [aria-hidden]", "Win against Hugo"
    assert_select ".lanes-result__how", "on points: #{mine} – #{theirs}"
    assert_select ".lanes-result__widest", "Widest margin"
    assert_select ".lanes-result__bar .lanes-score__half--mine .is-lit", (mine - theirs).clamp(0, 30)
    assert_select ".lanes-result__bar [data-duel-lanes-target]", 0
    assert_select ".lanes-result .duel-capsule__link", text: /DUEL CAPSULE WON/
    assert_select ".lanes-result__record > [aria-hidden=true]", "You 1 – 0 Hugo"
    assert_select ".lanes-result__feedback a[href=?]", new_feedback_path(feature: "duels", locale: :en), "Send feedback"
    assert_select ".lanes-result__actions a[href=?]", duels_path(locale: :en), "BACK TO DUELS"
    assert_select ".lanes-strikes__strike--mine .duel-face", minimum: 1
    assert_select ".lanes-strikes__strike--theirs", 0
    assert_select "ol.lanes-result__turns li", 4
    sentences = css_select(".lanes-result__turn .visually-hidden").map(&:text)
    assert_match(/\ATurn 1: you place .+, plus \d+; Hugo places .+, (?:plus \d+|0); score \d+ to \d+\.\z/, sentences.first)
    assert sentences.last.end_with?("score #{mine} to #{theirs}.")
    assert_equal "#{mine} – #{theirs}", css_select(".lanes-result__after").last.text

    open_board(@hugo, duel)
    assert_equal [ theirs, mine ], final_scores
    assert_select ".lanes-result__widest", 0
    assert_select "#lanes-result-heading [aria-hidden]", "Loss against Lea"
    assert_select ".lanes-result .duel-capsule, .lanes-result .duel-capsule-spent, [data-result-flash], [data-result-sparks]", 0

    get duel_path(token: duel.token, locale: :fr)
    assert_select "#lanes-result-heading [aria-hidden]", "Défaite contre Lea"
    assert_select ".lanes-result__how", "aux points\u202F: #{theirs} – #{mine}"
  end

  test "a win is marked only while its margin is the widest the player has had" do
    earlier = won_duel
    watched(earlier)
    duel = won_duel
    watched(duel)

    open_board(@lea, duel)
    assert_select ".lanes-result__widest", "Widest margin"

    win_on_points(earlier, challenger_score: duel.challenger_score + 1, opponent_score: duel.opponent_score)
    open_board(@lea, duel)
    assert_select ".lanes-result__widest", 0
  end

  test "a second win of the day says the capsule is already won" do
    watched(won_duel)
    duel = won_duel
    watched(duel)

    open_board(@lea, duel)

    assert_select ".lanes-result .duel-capsule-spent", text: /Duel capsule already won today\./
  end

  test "equal scores are a draw with no segment lit and no capsule" do
    duel = play_out(rigged_lanes_duel(challenger: [ 3, 3 ], opponent: [ 3, 3 ]))
    watched(duel)

    open_board(@lea, duel)

    assert_select "#lanes-result-heading [aria-hidden]", "Draw with Hugo"
    assert_select ".lanes-result__bar .is-lit, .duel-capsule, .duel-capsule-spent, [data-result-flash]", 0
  end

  def staked_duel(challenger:, opponent:)
    duel = trade_challenge
    accept(duel)
    duel.reload
    { challenger:, opponent: }.each do |role, values|
      rig(duel, role, [ values ] * 8)
      duel[:"#{role}_draw_order"] = (0...8).to_a
    end
    duel.save!
    play_out(duel).tap { watched(it) }
  end

  test "a staked win shows the cards received, the loser the cards given" do
    duel = staked_duel(challenger: [ 10, 3 ], opponent: [ 1, 1 ])
    given = Catalog::CardViews.call([ catalog_card_seasons(:rare_card_one).id ], locale: :en).values.sole

    open_board(@lea, duel)
    assert_select ".lanes-pot--won h3", "POT WON"
    assert_select ".lanes-pot--won .card--s", 1
    assert_select ".lanes-result [data-result-sparks]", 1

    open_board(@hugo, duel)
    assert_select ".lanes-pot--lost h3", "Stake lost"
    assert_select ".lanes-pot .card", 0
    assert_select ".lanes-pot__name", text: /#{Regexp.escape(given.title)}/
  end

  test "a staked draw returns the stakes" do
    duel = staked_duel(challenger: [ 3, 3 ], opponent: [ 3, 3 ])

    open_board(@lea, duel)

    assert_select ".lanes-pot--returned h3", "Stakes returned"
    assert_select ".lanes-pot__card", 0
  end

  test "a win by removal says why there is no capsule and nothing about points" do
    duel = started
    Game::LoseByRemoval.new.call(player: @hugo).value!

    open_board(@lea, duel)

    assert_select ".lanes-result__how", 0
    assert_select "#lanes-result-heading .visually-hidden", "Win against Hugo, 0 to 0"
    assert_select ".lanes-result__note", "No capsule: opponent removed from the game."
    assert_select ".lanes-result__turns", 0
  end

  test "a live duel's rematch challenges the online friend again" do
    duel = won_duel
    watched(duel)

    open_board(@lea, duel)
    assert_select "form[action='#{duel_challenges_path(locale: :en)}'] input[name=friend_token][value='#{@hugo.token}']"
    assert_select ".lanes-result__rematch button[aria-label='Rematch Hugo']", "REMATCH"

    post duel_challenges_path(locale: :en), params: { friend_token: @hugo.token, mode: "live" }

    assert_not_equal duel.token, Game::PendingChallenge.received(@hugo).token
  end

  test "a rematch waits while the player is in another live duel" do
    duel = won_duel
    watched(duel)
    ana = accounts_players(:administrator)
    befriend_online(@lea, ana)
    deck_of(ana, name: "Ana deck")
    go_online(ana)
    other = Game::ChallengeFriend.new.call(player: @lea, friend_token: ana.token).value!
    Game::AcceptChallenge.new.call(player: ana, token: other.token, move_number: other.move_number).value!
    go_online(@hugo)

    open_board(@lea, duel)

    assert_select ".lanes-result__rematch button[aria-disabled=true][aria-describedby=lanes-rematch-busy]", "REMATCH"
    assert_select "#lanes-rematch-busy", "Duel in progress"
  end

  test "a rematch with an offline friend opens the challenge sheet on a deferred duel" do
    duel = won_duel
    watched(duel)
    go_offline(@hugo)

    open_board(@lea, duel)
    path = duels_path(locale: :en, friend: @hugo.token, days: 1)
    assert_select ".lanes-result__rematch a[aria-label='Rematch Hugo'][href=?][data-turbo-prefetch=false]", path

    get path
    follow_redirect!
    assert_select "#challenge-friend-sheet[open] input[name=friend_token][value='#{@hugo.token}'][checked]"
    assert_select "#challenge-friend-sheet input[name=mode][value=deferred][checked]"
  end

  test "a deferred duel's rematch keeps its days per turn, even with the friend online" do
    duel = end_duel(duel_of(:lanes, deferred: true))
    go_online(@hugo)

    open_board(@lea, duel)
    path = duels_path(locale: :en, friend: @hugo.token, days: 2)
    assert_select ".lanes-result__rematch a[href=?]", path

    get path
    follow_redirect!
    assert_select "#challenge-friend-sheet input[name=mode][value=deferred][checked]"
    assert_select "#challenge-friend-sheet input[name=days][value='2'][checked]"
  end

  test "no rematch once the friendship is gone" do
    duel = won_duel
    watched(duel)
    Game::RemoveFriend.new.call(player: @lea, friend: @hugo).value!

    open_board(@lea, duel)

    assert_select ".lanes-result__rematch", 0
  end

  test "the last turn unwatched is staged before the result, and listed in the history" do
    duel = won_duel
    Game::SeeDuelTurns.new.call(player: @lea, token: duel.token, turn: 3).value!

    open_board(@lea, duel)

    assert_select "#duel-board[data-result=pending]"
    assert_select "template[data-duel-lanes-target=replay][data-turn='4']", 1
    assert_select ".lanes-board__table"
    assert_select ".lanes-result"
    assert_html_fixture "lanes_board_result", "#duel-board"

    get duels_path(locale: :en)
    assert_select ".duel-history a[href=?]", duel_path(token: duel.token, locale: :en)
  end

  def clock_seconds = css_select(".lanes-clock").map { [ it["data-duel-lanes-clock-seconds-value"].to_i, it.at_css(".lanes-clock__seconds").text.squish ] }

  def present(duel, player, until_at = 1.hour.from_now) = duel.seat_of(player).update!(present_until: until_at)

  def placements_for(duel, player, turn, cards = [ { card: turn - 1, lane: turn } ])
    assert_predicate Game::PlaceCards.new.call(player:, token: duel.token, turn:, cards:), :success?
  end

  test "an open live turn shows its clock in the header, never above 45, before and after RÉVÉLER" do
    freeze_time
    duel = started

    open_board(@lea, duel)

    assert_select ".lanes-board__header .lanes-clock[data-duel-lanes-clock-cap-value='45']", 1
    assert_equal [ [ 45, "45 s" ] ], clock_seconds

    duel.update!(move_deadline_at: 56.seconds.from_now)
    open_board(@lea, duel)
    assert_equal [ [ 56, "45 s" ] ], clock_seconds

    duel.update!(move_deadline_at: 8.seconds.from_now)
    placements_for(duel, @lea, 1)
    open_board(@lea, duel)
    assert_equal [ [ 8, "8 s" ] ], clock_seconds
  end

  test "a practice, a deferred and a finished duel have no clock and no connection line" do
    practice = Game::StartPracticeDuel.new.call(player: @lea).value!
    open_board(@lea, practice)
    assert_select ".lanes-clock, .lanes-score__link", 0

    deferred = duel_of(:lanes, deferred: true)
    open_board(@lea, deferred)
    assert_select ".lanes-board__turn", 1
    assert_select ".lanes-clock, .lanes-score__link", 0

    finished = end_duel(deferred)
    open_board(@lea, finished)
    assert_select ".lanes-clock, .lanes-score__link", 0
  end

  test "the connection lines name an absent friend until they are back or ready" do
    freeze_time
    duel = started
    present(duel, @lea)
    present(duel, @hugo)

    open_board(@lea, duel)
    assert_select "section[data-controller=duel-lanes-link] .lanes-score__link[role=status]", 1
    assert_select "[data-duel-lanes-link-target=own][hidden][data-seconds='60']", text: /Connection lost…/
    assert_select "[data-duel-lanes-link-target=friend]", 0

    present(duel, @hugo, 10.seconds.ago)
    open_board(@lea, duel)
    assert_select "[data-duel-lanes-link-target=friend][data-seconds='50']", text: /Hugo's connection lost…\s+50 s/
    assert_select "[data-duel-lanes-link-target=friend] .lanes-score__left[aria-hidden=true]", "50 s"
    assert_select ".lanes-clock", 1

    get duel_path(token: duel.token, locale: :fr)
    assert_select "[data-duel-lanes-link-target=friend]", text: /Connexion de Hugo perdue…\s+50 s/

    placements_for(duel, @hugo, 1)
    open_board(@lea, duel)
    assert_select "[data-duel-lanes-link-target=friend]", 0
  end

  test "a player whose last turn was empty is warned, the other is not" do
    duel = started
    present(duel, @lea)
    present(duel, @hugo)
    placements_for(duel, @hugo, 1, [ { card: 0, lane: 1 } ])
    travel 2.minutes
    present(duel, @lea)
    present(duel, @hugo)
    assert_predicate Game::RevealOverdueTurn.new.call(token: duel.token, turn: 1), :success?
    watched(duel)

    open_board(@lea, duel)
    assert_select ".lanes-score__warning", "Empty turn: one more and you lose the duel."

    get duel_path(token: duel.token, locale: :fr)
    assert_select ".lanes-score__warning", "Tour vide\u202F: encore un et vous perdez le duel."

    open_board(@hugo, duel)
    assert_select ".lanes-score__warning", 0
  end

  test "a turn confirmed with no card is played, not empty" do
    duel = started
    play_lanes_turn(duel, opponent: [ [ 0, 1 ] ])
    watched(duel)

    open_board(@lea, duel)

    assert_select ".lanes-score__warning", 0
  end

  test "a win and a loss by absence are headed by their line, without points" do
    duel = started
    placements_for(duel, @lea, 1)
    travel 2.minutes
    open_move = duel.reload.move_number

    assert_predicate Game::ForfeitByAbsence.new.call(token: duel.token, turn: 1), :success?

    open_board(@lea, duel)
    assert_select "#lanes-result-heading > .lanes-result__absence.kicker:first-child", "VICTORY BY FORFEIT"
    assert_select "#lanes-result-heading [aria-hidden]", "Win against Hugo"
    assert_select ".lanes-result__how, .lanes-result__widest", 0
    assert_equal [ 0, 0 ], final_scores
    assert_select ".lanes-clock", 0

    get duel_path(token: duel.token, locale: :fr)
    assert_select ".lanes-result__absence", "VICTOIRE PAR ABANDON"

    open_board(@hugo, duel)
    assert_select ".lanes-result__absence", "Defeat: time ran out"
    get duel_path(token: duel.token, locale: :fr)
    assert_select ".lanes-result__absence", "Défaite\u202F: temps écoulé"

    html = capture_broadcasts(DuelStream.name(duel.seat_of(@lea).stream_key, :en)) { DuelStreamJob.perform_now(duel.id) }.join
    assert_operator Integer(html[/data-move-number=\\?"(\d+)/, 1]), :>, open_move
  end

  test "a second empty turn ends the duel by absence on a newer board" do
    duel = started
    present(duel, @lea)
    present(duel, @hugo)
    travel 2.minutes
    present(duel, @lea)
    present(duel, @hugo)
    assert_predicate Game::RevealOverdueTurn.new.call(token: duel.token, turn: 1), :success?
    placements_for(duel, @hugo, 2, [ { card: 0, lane: 1 } ])
    open_move = duel.reload.move_number
    travel 2.minutes
    present(duel, @lea)
    present(duel, @hugo)
    assert_predicate Game::RevealOverdueTurn.new.call(token: duel.token, turn: 2), :success?

    html = capture_broadcasts(DuelStream.name(duel.seat_of(@lea).stream_key, :en)) { DuelStreamJob.perform_now(duel.id) }.join

    assert_includes html, "Defeat: time ran out"
    assert_operator Integer(html[/data-move-number=\\?"(\d+)/, 1]), :>, open_move
  end

  test "a draw by absence has no absence line" do
    duel = started
    travel 2.minutes
    assert_predicate Game::ForfeitByAbsence.new.call(token: duel.token, turn: 1), :success?

    open_board(@lea, duel)

    assert_select "#lanes-result-heading [aria-hidden]", "Draw with Hugo"
    assert_select ".lanes-result__absence", 0
  end

  test "the job renders each seat its finished board" do
    duel = won_duel
    key = duel.seat_of(@hugo).stream_key

    html = capture_broadcasts(DuelStream.name(key, :fr)) { DuelStreamJob.perform_now(duel.id) }.join

    assert_includes html, "Défaite contre Lea"
    assert_includes html, duels_path(locale: :fr)
    assert_no_draw_order(html, duel)
  end

  test "a lapsed lanes challenge still sends each seat back" do
    duel = end_duel(challenge_of(:lanes))

    [ @lea, @hugo ].each do |player|
      visit_as(player, duel_path(token: duel.token, locale: :en))
      assert_redirected_to duels_path(locale: :en)
    end
  end

  test "a finished version-2 duel, live or deferred, reads its verdict, opponent, ending and date and nothing of its shots" do
    [ false, true ].each do |deferred|
      duel = finish_shooting(duel_of(:shooting, deferred:), ending: "ko")

      visit_as(@lea, duel_path(token: duel.token, locale: :en))

      assert_select "#duel-result[data-outcome=win] .duel-result__verdict", I18n.t("duels.board.verdict.win", locale: :en)
      assert_select "#duel-result .duel-result__versus", /Hugo/
      assert_select "#duel-result .duel-result__margin", "K.O.!"
      assert_select "#duel-result time[datetime=?]", duel.ended_at.utc.iso8601
      assert_select ".lanes-result, #duel-result .card", false
    end
  end

  test "a finished version-2 duel opens with the deleted player's name once the opponent is gone" do
    duel = finish_shooting(duel_of(:shooting), result: "opponent", ending: "removed")
    duel.seats.find_by!(role: "opponent").update_columns(player_id: nil)

    visit_as(@lea, duel_path(token: duel.token, locale: :en))

    assert_select "#duel-result[data-outcome=loss] .duel-result__versus", /#{I18n.t("player_name.anonymous", locale: :en)}/
  end

  test "a challenged lanes duel opens on its challenge for each seat" do
    duel = challenge_of(:lanes)

    visit_as(@lea, duel_path(token: duel.token, locale: :en))
    assert_response :success
    assert_select "form[action='#{cancel_duel_challenge_path(token: duel.token, locale: :en)}']"
    assert_no_draw_order(response.body, duel)

    visit_as(@hugo, duel_path(token: duel.token, locale: :en))
    assert_response :success
    assert_select ".duel-board__line"
    assert_no_draw_order(response.body, duel)
  end

  test "a deferred lanes challenge reads its days per move and the other deck" do
    duel = challenge_of(:lanes, deferred: true)
    duel.update!(challenger_cards: duel.challenger_cards + duel.challenger_cards.first(2))

    visit_as(@hugo, duel_path(token: duel.token, locale: :en))

    assert_response :success
    assert_select ".duel-sent__hint", I18n.t("duels.challenge.deferred.days", count: 2, locale: :en)
    assert_select ".duel-offer__heading", "Lea's 10 cards"
    assert_select ".duel-challenge__card", 10
    assert_no_draw_order(response.body, duel)
  end

  test "the live challenge shows on the duels screen, received and sent" do
    duel = challenge_of(:lanes)

    visit_as(@hugo, duels_path(locale: :en))
    assert_select "#challenge-received .duel-challenge__card", 8
    assert_no_draw_order(response.body, duel)

    visit_as(@lea, duel_challenge_path(token: duel.token, locale: :en))
    assert_response :success
    assert_select "turbo-frame#challenge-sent"
    assert_no_draw_order(response.body, duel)

    accept(duel)
    visit_as(@lea, duel_challenge_path(token: duel.token, locale: :en))
    assert_response :success
    assert_no_draw_order(response.body, duel)
  end

  test "a trade whose lanes duel lapsed unplayed is open again and says nobody played" do
    duel = trade_challenge
    accept(duel)
    travel 49.hours
    sweep_duel_deadlines

    visit_as(@lea, trade_path(token: @trade.token, locale: :en))
    assert_response :success
    assert_select ".trade-duel__verdict", I18n.t("trades.duel.verdict.unplayed", locale: :en)
    assert_select ".trade-duel__lives, .trade-duel__score, .trade-duel__play", 0
    assert_select "form[action='#{accept_trade_path(token: @trade.token, locale: :en)}']"
    assert_select "#trade-duel-sheet", 0

    get trades_path(locale: :en)
    assert_response :success
  end

  test "a trade played as a lanes duel renders at each state, with its turn and scores and no lives or shot" do
    duel = trade_challenge
    days = I18n.t("trades.duel.deferred", count: 3, locale: :en)

    [ @lea, @hugo ].each do |player|
      visit_as(player, trade_path(token: @trade.token, locale: :en))
      assert_response :success
      assert_select ".trade-duel__fact", days
      assert_no_draw_order(response.body, duel)
    end

    accept(duel)
    [ @lea, @hugo ].each do |player|
      visit_as(player, trade_path(token: @trade.token, locale: :en))
      assert_response :success
      assert_select ".trade-duel__fact", days
      assert_select ".trade-duel__turn", I18n.t("trades.duel.lanes_turn.yours", number: 1, locale: :en)
      assert_select ".trade-duel__lives", I18n.t("trades.duel.scores", mine: 0, theirs: 0, name: (player == @lea ? @hugo : @lea).persona_name, locale: :en)
      assert_select ".trade-duel__fact", { text: /to shoot/, count: 0 }
      assert_select ".trade-duel__fact", { text: /Shot/, count: 0 }
      assert_no_draw_order(response.body, duel)

      get trades_path(locale: :en)
      assert_response :success
      friend = player == @lea ? @hugo : @lea
      assert_match(/#{Regexp.escape(I18n.t("trades.row.duel_your_turn", locale: :en))}/i, css_select("body").text)
      assert_not_includes css_select("body").text, I18n.t("trades.row.duel_their_turn", name: friend.persona_name, locale: :en)
    end

    Game::LoseByRemoval.new.call(player: @hugo).value!
    visit_as(@lea, trade_path(token: @trade.token, locale: :en))
    assert_response :success
    assert_select ".trade-duel__verdict"
    assert_select ".trade-duel__lives", I18n.t("trades.duel.final_scores", mine: 0, theirs: 0, name: @hugo.persona_name, locale: :en)
    assert_no_draw_order(response.body, duel)
  end

  def practice_duel = Game::StartPracticeDuel.new.call(player: @lea).value!

  test "a practice board is the live one with no clock and says where the bot's deck comes from" do
    duel = practice_duel

    open_board(@lea, duel)

    assert_select "h1", "Duel against Bot"
    assert_select ".lanes-opponent__note", "Deck drawn from the catalog"
    assert_select ".lanes-clock", 0
    assert_select ".lanes-lane", 3
    visit_as(@lea, duel_path(token: duel.token, locale: :fr))
    assert_select ".lanes-opponent__note", "Deck tiré du catalogue"
  end

  test "a finished practice duel says it counts for nothing, with no capsule, record or rematch" do
    duel = practice_duel
    1.upto(4) do |turn|
      Game::PlaceBotCards.new.call(token: duel.token, turn:).value!
      card = next_hand_card(duel.token)
      Game::PlaceCards.new.call(player: @lea, token: duel.token, turn:, cards: [ { card:, lane: turn.clamp(1, 3) } ]).value!
    end
    Game::SeeDuelTurns.new.call(player: @lea, token: duel.token, turn: 4).value!

    open_board(@lea, duel)

    assert_select ".lanes-result__note", "Practice: counts for nothing."
    assert_select ".lanes-result__widest", 0
    assert_select ".lanes-result .duel-capsule__link, .lanes-result__record, .lanes-result__rematch", 0
    assert_select ".lanes-result__actions form[action=?] button", duel_practice_path(locale: :en), "PLAY AGAIN"
    assert_equal Game::DuelRecord::NONE, Game::DuelRecord.call(@lea)
    assert_empty Game::RecentDuels.call(@lea)
  end

  def revealed
    duel = started
    play_lanes_turn(duel, challenger: [ [ 0, 1 ], [ 1, 2 ] ], opponent: [ [ 0, 1 ], [ 1, 3 ] ])
    duel
  end

  def replay_lanes = css_select("template[data-duel-lanes-target=replay] .lanes-lane")

  def staged(side, selector = ".lanes-card") = replay_lanes.map { it.css(".lanes-lane__side--#{side} > #{selector}").size }

  test "an unseen turn is replayed from the board before it" do
    duel = revealed

    open_board(@lea, duel)

    assert_select "template[data-duel-lanes-target=replay][data-turn='1'][data-mine-score='0'][data-theirs-score='0'][data-drawn='4 5']", 1
    assert_select "template[data-seen-url=?]", duel_seen_path(token: duel.token, locale: :en)
    assert_select "template[data-duel-lanes-target=replay] ul[data-opponent-hand] button", 4
    assert_select "template .lanes-board__turn > [aria-hidden=true]", "Turn 1 / 4"
    assert_select "template .lanes-player__pile", "DRAW PILE 4"
    assert_equal [ [ 1, 1, 0 ], [ 1, 0, 1 ] ], [ staged("mine"), staged("theirs") ]
    assert_equal [ [ 1, 1, 0 ], [ 1, 0, 1 ] ], [ staged("mine", "[data-placed]"), staged("theirs", "[data-placed]") ]
    assert_equal [ [ 0, 0, 0 ], [ 1, 0, 0 ] ], [ staged("mine", "[data-out]"), staged("theirs", "[data-out]") ]
    assert_equal [ "+10", "+10", "0" ], replay_lanes.map { it.at_css("[data-stage-before]").text }
    assert_equal [ "+4", "+10", "−1" ], replay_lanes.map { it.at_css("[data-stage-after]").text }
    assert_equal [ [ "4", "0" ], [ "10", "0" ], [ "0", "1" ] ], replay_lanes.map { [ it["data-mine-dealt"], it["data-theirs-dealt"] ] }
    assert_html_fixture "lanes_board_reveal", "#duel-board"

    get duel_path(token: duel.token, locale: :fr)
    assert_select "template .lanes-board__turn > [aria-hidden=true]", "Tour 1 / 4"
  end

  test "the turn the seat has watched is not replayed again" do
    duel = revealed

    sign_in(@lea)
    post duel_seen_path(token: duel.token, locale: :en), params: { turn: 1 }
    assert_response :no_content

    open_board(@lea, duel)
    assert_select "template[data-duel-lanes-target=replay]", 0

    open_board(@hugo, duel)
    assert_select "template[data-duel-lanes-target=replay]", 1
  end

  test "a player with no seat cannot mark a lanes turn watched" do
    duel = revealed
    sign_in(accounts_players(:administrator))

    post duel_seen_path(token: duel.token, locale: :en), params: { turn: 1 }

    assert_response :forbidden
  end

  def post_placement(player, duel, cards, turn: 1, **options)
    sign_in(player)
    post duel_placements_path(token: duel.token, locale: :en), params: { turn:, cards: cards.map { |card, lane| { card:, lane: } } }, **options
  end

  def placed_rows(duel) = Game::DuelByToken.call(duel.token).placements.map { [ it.role, it.card_index, it.lane ] }

  test "a placement replaces the board, or redirects to the duel, with the seat's own cards laid" do
    duel = started

    post_placement(@lea, duel, [ [ 0, 1 ] ], as: :turbo_stream)
    assert_response :success
    assert_select "turbo-stream[action=replace][target=duel-board]"
    assert_equal [ [ "challenger", 0, 1 ] ], placed_rows(duel)

    post_placement(@lea, duel, [ [ 1, 2 ] ])
    assert_redirected_to duel_path(token: duel.token, locale: :en)
    assert_response :see_other
    assert_equal [ [ "challenger", 0, 1 ] ], placed_rows(duel)
  end

  test "after its commit a seat reads its cards in their lanes, empty places, the budget spent and READY" do
    duel = started
    post_placement(@lea, duel, [ [ 1, 3 ] ])

    open_board(@lea, duel)

    assert_equal [ 0, 0, 1 ], cards_by_lane(:mine)
    assert_select ".lanes-lane__side--mine .card__cost", 0
    assert_select ".lanes-player__hand [data-duel-lanes-target=card] .card", 3
    assert_select ".lanes-player__hand .lanes-card:nth-child(2).lanes-card--empty", 1
    assert_select ".lanes-player__budget > [aria-hidden=true]", "BUDGET 11 / 20"
    assert_select ".lanes-player__reveal.button--ready[aria-disabled=true]", "READY"
    assert_select ".lanes-player__reveal .pixel-icon", 1
    assert_select ".lanes-board__ready", 0
    assert_select "turbo-cable-stream-source[channel=DuelSeatChannel]", 1
    assert_equal %w[0 0 0], figures, "the script adds the committed cards to the figures"
  end

  test "the other seat reads only that its opponent is ready, in each locale" do
    duel = started
    post_placement(@lea, duel, [ [ 1, 3 ] ])

    open_board(@hugo, duel)

    assert_select ".lanes-board__header .lanes-board__ready", "READY"
    assert_select ".lanes-board__header .lanes-board__ready .pixel-icon", 1
    assert_equal [ [ 0, 0, 0 ], [ 0, 0, 0 ] ], [ cards_by_lane(:mine), cards_by_lane(:theirs) ]
    assert_select ".lanes-player__reveal", "REVEAL"
    assert_select ".lanes-player__budget > [aria-hidden=true]", "BUDGET 0 / 20"

    get duel_path(token: duel.token, locale: :fr)
    assert_select ".lanes-board__header .lanes-board__ready", "PRÊT"
  end

  test "a refused placement redirects to the duel with its reason" do
    duel = started

    post_placement(@lea, duel, [])

    assert_redirected_to duel_path(token: duel.token, locale: :en)
    assert_equal I18n.t("errors.game.no_card", locale: :en), flash[:alert]
  end

  test "hostile placement parameters are refused without an error" do
    duel = started
    sign_in(@lea)

    [ { turn: "1", cards: "x" }, { turn: { a: 1 }, cards: [ "x" ] }, { turn: "1", cards: { card: "9", lane: "1" } },
      { turn: "1", cards: [ { card: [ 1 ], lane: { x: 1 } } ] }, { turn: "9" * 40, cards: [ { card: "9" * 40, lane: "a" } ] }, {} ].each do |params|
      post duel_placements_path(token: duel.token, locale: :en), params: params

      assert_response :see_other, params.inspect
    end
    assert_empty placed_rows(duel)
  end

  test "a placement by a player with no seat or on an unknown duel is forbidden" do
    duel = started

    post_placement(accounts_players(:administrator), duel, [ [ 0, 1 ] ])
    assert_response :forbidden

    sign_in(@lea)
    post duel_placements_path(token: "x" * 24, locale: :en), params: { turn: 1 }
    assert_response :forbidden
    assert_empty placed_rows(duel)
  end
end
