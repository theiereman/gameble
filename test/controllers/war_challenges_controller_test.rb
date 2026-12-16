require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/live_duels"
require_relative "../../app/domains/game/test/support/squad_wars"
require_relative "../../app/domains/accounts/test/support/presence_records"

# Challenging an opposing member from the war screen: the row's action, the sheet it opens and the line about a duel that could end too late.
class WarChallengesControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include LiveDuels
  include SquadWars
  include PresenceRecords

  setup do
    build_war(starts_at: Time.current.utc.beginning_of_week)
    @mine = @ours.first
    @rival = @theirs.first
    @rival.update!(persona_name: "Max")
    [ @mine, @rival ].each { deck_of(it, values: Array.new(8) { [ 5, 3 ] }) }
    Presences.open(@mine, @rival)
    sign_in(@mine)
  end

  def theirs_rows = css_select(".war__roster--theirs .war-roster__table tbody tr")

  test "an opposing row offers DÉFIER, the squad's own rows do not" do
    get war_path(locale: :en)

    assert_select ".war__roster--theirs .war-roster__table a.button[href=?]", duels_path(locale: :en, friend: @rival.token), text: "CHALLENGE"
    assert_select ".war__roster--ours .war-roster__challenge", 0
  end

  test "a challenge sent shows Challenge sent in its place, and the week's head-to-head shows once a war duel has ended" do
    get war_path(locale: :en)
    assert_select ".war__roster--theirs .war-roster__record", 0

    finish_war_duel(@mine, @rival, at: Time.current - 1.hour)
    Game::ChallengeFriend.new.call(player: @mine, friend_token: @rival.token).value!
    get war_path(locale: :en)

    assert_select ".war__roster--theirs .war-roster__record", text: "You 1 – 0 Max"
    assert_select ".war__roster--theirs .war-roster__status", text: "Challenge sent"
    assert_select ".war__roster--theirs .war-roster__challenge[aria-label=?]", "Challenge #{@theirs.last.persona_name}"
    assert_select ".war__roster--theirs .war-roster__challenge[aria-label=?]", "Challenge Max", 0
  end

  test "an opponent in a live duel reads Duel in progress" do
    Presences.open(@ours.last)
    deck_of(@ours.last, values: Array.new(8) { [ 5, 3 ] })
    Game::ChallengeFriend.new.call(player: @rival, friend_token: @ours.last.token).value!

    get war_path(locale: :en)

    assert_select ".war__roster--theirs .war-roster__status", text: "Duel in progress"
  end

  test "a settling war offers no challenge" do
    travel_to @war.ends_at + 1.minute

    get war_path(locale: :en)

    assert_response :success
    assert_select ".war-roster__challenge", 0
    assert_select ".war-roster__status", 0
  end

  test "DÉFIER opens the sheet on that opponent, titled by name, with no stake and no seum gauge" do
    get duels_path(locale: :en, friend: @rival.token)
    follow_redirect!

    assert_select "#challenge-friend-sheet[open] .modal__title", "Challenge Max"
    assert_select "#challenge-friend-sheet input[name=friend_token][value=?][checked]", @rival.token
    assert_select "#challenge-friend-sheet input[name=mode][value=live][checked]"
    assert_select "#challenge-friend-sheet", text: /stake|seum/i, count: 0
  end

  test "an opponent who is not online opens the sheet on a deferred duel" do
    forget_presence(@rival)

    get duels_path(locale: :en, friend: @rival.token)
    follow_redirect!

    assert_select "#challenge-friend-sheet input[name=mode][value=deferred][checked]"
  end

  test "a player who is no opponent cannot be picked" do
    stranger = accounts_players(:moderator)

    get duels_path(locale: :en, friend: stranger.token)
    follow_redirect!

    assert_select "#challenge-friend-sheet .modal__title", "Challenge a friend"
    assert_select "#challenge-friend-sheet input[name=friend_token][checked]", 0
  end

  test "the too-late line lists the modes whose deadlines cannot finish before the war's end" do
    travel_to @war.starts_at + 1.minute
    Presences.open(@mine, @rival)

    get duels_path(locale: :en, friend: @rival.token)
    follow_redirect!

    assert_html_fixture "challenge_sheet_war_opponent", "#challenge-friend-sheet"
    assert_select "#challenge-friend-sheet .duel-challenge__too-late[data-late-for=?][data-late-friend=?][hidden]", "2 3", @rival.token
  end

  test "near the end the line shows at once for a live duel, since a deferred one is late too" do
    travel_to @war.ends_at - 1.minute
    Presences.open(@mine, @rival)

    get duels_path(locale: :en, friend: @rival.token)
    follow_redirect!

    assert_select "#challenge-friend-sheet .duel-challenge__too-late[data-late-for=?]:not([hidden])", "live 1 2 3"
  end

  test "a received war challenge shows the line above its answer when it could end late" do
    travel_to @war.ends_at - 1.minute
    Presences.open(@mine, @rival)
    duel = Game::ChallengeFriend.new.call(player: @rival, friend_token: @mine.token).value!
    assert_equal @war.id, duel.squad_war_id

    get duels_path(locale: :en)

    assert_select "#challenge-received-dialog .duel-challenge__too-late", text: /could end after the war/
  end
end
