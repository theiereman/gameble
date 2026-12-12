require "application_system_test_case"
require_relative "../support/active_titles"
require_relative "../support/steam_sign_in"

# The service star opened in place from a title; where titles show is asserted by the controller tests.
class ServiceTitlesTest < ApplicationSystemTestCase
  include ActiveTitles
  include SteamSignIn

  SHEET = "dialog#service-star-sheet".freeze
  PHONE = [ 390, 844 ].freeze

  def graded_public_member
    member = accounts_players(:player)
    member.update_columns(persona_name: "Léa")
    claim_bonus_days(member, 14)
    complete_sets(member, 2)
    claim_bonus_days(accounts_players(:administrator), 1)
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
end
