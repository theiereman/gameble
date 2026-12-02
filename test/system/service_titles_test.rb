require "application_system_test_case"
require_relative "../support/active_titles"
require_relative "../support/holdings"
require_relative "../support/steam_sign_in"

# A member's post shows beside their name on every screen that names them.
class ServiceTitlesTest < ApplicationSystemTestCase
  include ActiveTitles
  include Holdings
  include SteamSignIn

  SHEET = "dialog#service-star-sheet".freeze
  PHONE = [ 390, 844 ].freeze

  def graded_public_member
    member = accounts_players(:player)
    member.update_columns(persona_name: "Léa")
    claim_days(member, 14)
    complete_sets(member, 2)
    claim_days(accounts_players(:administrator), 1)
    grade_members
    member
  end

  def assert_focused(selector)
    eventually("focus should be on #{selector}") { evaluate_script("document.activeElement?.matches(#{selector.to_json})") }
  end

  def assert_star_of(member)
    assert_selector SHEET, visible: true
    eventually("the star should be a modal dialog") { evaluate_script("document.querySelector('#{SHEET}').matches(':modal')") }
    within(SHEET) do
      assert_selector ".service-star__heading", text: "Archiviste junior"
      assert_selector ".service-star__service", text: "Service des Archives"
      assert_selector "svg.service-star__radar"
      assert_selector ".service-star__row", count: 5
      shares = [ "top 50\u202F%", "top 100\u202F%", "top 100\u202F%", "top 100\u202F%", "top 100\u202F%" ]
      eventually("the shares should read #{shares}") { all(".service-star__share").map(&:text) == shares }
    end
    assert_focused "#{SHEET} .service-star__heading"
  end

  test "a visitor reads the junior archivist's post on a French public profile after the job runs" do
    member = accounts_players(:player)
    member.update_columns(persona_name: "Léa")
    claim_days(member, 14)
    complete_sets(member, 1)

    grade_members
    visit brother_path(locale: :fr, token: member.token)

    assert_selector ".profile-band .profile-title", text: "Archiviste junior"
  end

  test "a member reads their own post in the feed and the settings, and their friend's in a trade and on the friend's profile" do
    hugo = accounts_players(:player)
    lea = accounts_players(:moderator)
    hugo.update!(persona_name: "Hugo")
    lea.update!(persona_name: "Lea")
    low, high = [ hugo.id, lea.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
    wear_post(hugo)
    wear_post(lea, service: "bourse", grade: 3)
    portal = catalog_card_seasons(:portal_one).id
    depths = catalog_card_seasons(:rare_card_one).id
    hold(hugo, portal, 1)
    hold(lea, depths, 1)
    Game::ProposeTrade.new.call(player: lea, recipient: hugo, offer: { depths => 1 }, request: { portal => 1 }).value!
    create_pack(hugo, cards: [ fixture_tier_ids[3] ] * 5)
    Game::OpenPack.new.call(player: hugo).value!
    sign_in_browser(hugo.steam_id, locale: :fr)

    visit feed_path(locale: :fr)
    assert_selector ".feed__who .profile-title", text: /\AArchiviste junior\z/i

    visit trades_path(locale: :fr)
    assert_selector ".trade-side--friend .profile-title", text: "Comptable"

    visit friend_profile_path(locale: :fr, token: lea.token)
    assert_selector ".friend-profile__head .profile-title", text: "Comptable"

    visit settings_path(locale: :fr)
    assert_selector ".settings-summary .profile-title", text: "Archiviste junior"
  end

  test "a member opens another member's star from the feed and Escape brings them back to the title" do
    member = graded_public_member
    create_pack(member, cards: [ fixture_tier_ids[3] ] * 5)
    Game::OpenPack.new.call(player: member).value!
    sign_in_browser(accounts_players(:moderator).steam_id, locale: :fr)

    visit feed_path(locale: :fr)
    chip = ".feed__who a.profile-title[href='#{brother_services_path(locale: :fr, token: member.token)}']"
    find(chip, match: :first).click

    assert_star_of(member)
    page.send_keys(:escape)
    assert_no_selector SHEET, visible: true
    assert_focused chip

    find(chip, match: :first).click
    assert_star_of(member)
  end

  test "a visitor opens the star in place from a public profile, a bottom sheet on a phone" do
    member = graded_public_member
    resize_to(*PHONE)

    visit brother_path(locale: :fr, token: member.token)
    find(".profile-band a.profile-title").click

    assert_star_of(member)
    assert_current_path brother_path(locale: :fr, token: member.token)
    eventually("the sheet should rest on the bottom edge") do
      evaluate_script("Math.abs(document.querySelector('#{SHEET} .bottom-sheet__panel').getBoundingClientRect().bottom - window.innerHeight) < 2")
    end
  end

  test "a private friend's title in a trade is plain text" do
    hugo = accounts_players(:player)
    lea = accounts_players(:moderator)
    lea.update!(role: "player")
    low, high = [ hugo.id, lea.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
    wear_post(lea, service: "bourse", grade: 3)
    portal = catalog_card_seasons(:portal_one).id
    depths = catalog_card_seasons(:rare_card_one).id
    hold(hugo, portal, 1)
    hold(lea, depths, 1)
    Game::ProposeTrade.new.call(player: lea, recipient: hugo, offer: { depths => 1 }, request: { portal => 1 }).value!
    lea.update!(visibility: "private")
    sign_in_browser(hugo.steam_id, locale: :fr)

    visit trades_path(locale: :fr)

    assert_selector ".trade-side--friend span.profile-title", text: "Comptable"
    assert_no_selector ".trade-side--friend a.profile-title"
  end
end
