require "test_helper"
require_relative "../support/active_titles"
require_relative "../support/game_packs"
require_relative "../support/holdings"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/set_tiers"

# The post or staff title a player wears shows beside their name on the
# profile screens, in the settings and in the feed, always through the one
# markup; a trade's board shows none.
class ActiveTitleDisplayTest < ActionDispatch::IntegrationTest
  include ActiveTitles
  include GamePacks
  include Holdings
  include ServiceGrades
  include SteamSignIn
  include Friendships
  include SetTiers

  FRENCH_TEXT = "Archiviste junior".freeze

  setup do
    @alice = accounts_players(:player)
    @bob = accounts_players(:moderator)
    @alice.update!(persona_name: "Hugo")
    @bob.update!(persona_name: "Lea")
    make_friends(@alice, @bob)
  end

  def shown(selector = ".profile-title") = css_select(selector).map { it.text.squish }

  def open_epic(player)
    create_pack(player, cards: [ fixture_tier_ids[3] ] * 5)
    Game::OpenPack.new.call(player:).value!
  end

  def propose_trade
    portal = catalog_card_seasons(:portal_one).id
    depths = catalog_card_seasons(:rare_card_one).id
    hold(@alice, portal, 1)
    hold(@bob, depths, 1)
    Game::ProposeTrade.new.call(player: @bob, recipient: @alice, offer: { depths => 1 }, request: { portal => 1 }).value!
  end

  test "a public profile and its card show the worn post in English and in French, and none for a member without one" do
    claim_bonus_days(@bob, 14)
    complete_sets(@bob, 1)
    claim_bonus_days(@alice, 1)
    grade_members

    get brother_path(locale: :en, token: @bob.token)
    assert_equal [ "Junior Archivist" ], shown(".profile-band .profile-title")

    get brother_path(locale: :fr, token: @bob.token)
    assert_equal [ "Archiviste junior" ], shown(".profile-band .profile-title")

    get brother_summary_path(locale: :fr, token: @bob.token)
    assert_equal [ "Archiviste junior" ], shown(".player-card .profile-title")
    assert_select ".player-card a.profile-title[href=?]", brother_services_path(locale: :fr, token: @bob.token)

    get brother_path(locale: :en, token: @alice.token)
    assert_empty shown
  end

  test "a member with no daily bonus in 30 days shows no post" do
    claim_bonus_days(@bob, 14, last: 31.days.ago.utc.to_date)
    complete_sets(@bob, 1)
    grade_members(now: 31.days.ago)
    assert graded_member?(@bob)

    get brother_path(locale: :en, token: @bob.token)
    assert_empty shown
  end

  test "a player holding only set tiers shows no title anywhere" do
    record_set_tier!(@bob, catalog_sets(:valve_one).id, "silver")
    open_epic(@bob)
    sign_in(@alice)

    get friend_profile_path(locale: :en, token: @bob.token)
    assert_empty shown
    get feed_path(locale: :en)
    assert_empty shown
  end

  test "the settings show the signed-in player's own post" do
    wear_post(@alice)
    sign_in(@alice)

    get settings_path(locale: :en)

    assert_equal [ ACTIVE_TITLE_TEXT ], shown(".settings-summary .profile-title")
  end

  test "a friend's profile frame shows their post" do
    wear_post(@bob)
    sign_in(@alice)

    get friend_profile_path(locale: :fr, token: @bob.token)

    assert_equal [ FRENCH_TEXT ], shown(".friend-profile__head .profile-title")
    assert_select ".friend-profile__head a.profile-title[href=?]", brother_services_path(locale: :fr, token: @bob.token)

    get friends_path(locale: :fr)
    assert_select "dialog#service-star-sheet", 1
  end

  test "a feed line shows the post of the player it names, in English and in French" do
    wear_post(@alice)
    open_epic(@alice)
    open_epic(@bob)

    get feed_path(locale: :en)
    assert_equal [ ACTIVE_TITLE_TEXT ], shown(".feed__sentence .profile-title").uniq

    get feed_path(locale: :fr)
    assert_equal [ FRENCH_TEXT ], shown(".feed__sentence .profile-title").uniq
  end

  test "a feed line shows the staff title a moderator chose" do
    Game::ChooseTitleDisplay.new.call(player: @bob, display: "staff").value!
    open_epic(@bob)

    get feed_path(locale: :fr)

    assert_equal [ "Officier" ], shown(".feed__sentence .profile-title").uniq
  end

  test "the feed reads the titles of all the players it names in one query" do
    [ @alice, @bob ].each { wear_post(it) && open_epic(it) }
    queries = []
    count = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?("title_display") }

    ActiveSupport::Notifications.subscribed(count, "sql.active_record") { get feed_path(locale: :en) }

    assert_equal 1, queries.size
    assert_equal [ ACTIVE_TITLE_TEXT ], shown(".feed__sentence .profile-title").uniq
  end

  test "a trade's board shows no title, even when both players wear one" do
    wear_post(@alice)
    wear_post(@bob)
    propose_trade
    sign_in(@alice)

    get trades_path(locale: :en)

    assert_select ".trade-side"
    assert_empty shown(".trade-side .profile-title")
  end

  test "a feed line's title opens the star in the feed's sheet, and a profile's band title in the profile's" do
    wear_post(@alice)
    open_epic(@alice)

    get feed_path(locale: :en)
    assert_select ".feed__sentence a.profile-title[data-bottom-sheet-opens=service-star-sheet][href=?]", brother_services_path(locale: :en, token: @alice.token)
    assert_select "dialog#service-star-sheet", 1

    get brother_path(locale: :en, token: @alice.token)
    assert_select ".profile-band a.profile-title[href=?]", brother_services_path(locale: :en, token: @alice.token)
    assert_select "dialog#service-star-sheet", 1
  end

  test "the settings and the Me title opener keep their title as plain text" do
    wear_post(@alice)
    sign_in(@alice)

    get settings_path(locale: :en)
    assert_select ".settings-summary a.profile-title", false

    get me_path(locale: :en)
    assert_select ".me-opener a.profile-title, .me-opener .profile-title--link", false
    assert_select ".profile-band a.profile-title", 1
  end

  test "a holder of a seat shows their seat in gold on their profile and in the feed" do
    wear_post(@bob)
    seat!("archives", 1, @bob)
    open_epic(@bob)
    sign_in(@alice)

    get brother_path(locale: :fr, token: @bob.token)
    assert_equal [ "Direction des Archives" ], shown(".profile-band .profile-title--seat")

    get feed_path(locale: :fr)
    assert_equal [ "Direction des Archives" ], shown(".feed__sentence .profile-title--seat").uniq
  end
end
