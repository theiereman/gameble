require "application_system_test_case"
require_relative "../support/exact_viewport"
require_relative "../support/squad_fixtures"
require_relative "../support/steam_sign_in"

# The staff queue on the back-office dashboard: the chip's badge and the list move without a reload, a name is settled from the list, and the panel fits a narrow phone.
class StaffQueueTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper
  include ExactViewport
  include SquadFixtures
  include SteamSignIn

  setup do
    @world = build_squad_world
    @squad = @world.public_squad
    @squad.update_columns(name_review: "flagged", name_review_at: 2.hours.ago)
    @moderator = accounts_players(:moderator)
  end

  def badge_is(count) = assert_selector "#player-menu-badge .player-chip__badge", exact_text: count.to_s

  test "the chip's badge and the dashboard's list follow the queue live and a name is kept from the list, the focus moving on" do
    other = @world.full_squad
    other.update_columns(name_review: "unchecked", name_review_at: 1.hour.ago)
    sign_in_browser(@moderator.steam_id)
    visit back_office_path(locale: :en)
    badge_is 2
    assert_selector "turbo-cable-stream-source[connected]", visible: :all

    within(".staff-queue") do
      assert_selector ".staff-queue__row", count: 2
      assert_selector ".staff-queue__kind", text: "Squad name not checked"
      click_on "KEEP THE NAME", match: :first
      assert_selector ".staff-queue__row", count: 1
      assert_selector ".staff-queue__text", text: other.name
    end
    badge_is 1
    assert_equal "clear", @squad.reload.name_review

    @world.private_squad.update_columns(name_review: "flagged", name_review_at: Time.current)
    StaffQueueJob.perform_now
    badge_is 2
    within(".staff-queue") { assert_selector ".staff-queue__row", count: 2 }
  end

  test "the panel and its list fit 320 pixels, with targets of 44 pixels, at double text size" do
    sign_in_browser(@moderator.steam_id)
    viewport(320, 568)
    visit back_office_path(locale: :en)
    page.execute_script("document.documentElement.style.fontSize = '200%'")
    assert_selector ".staff-queue .staff-queue__row", count: 1

    panel = evaluate_script("(() => { const r = document.querySelector('.staff-queue').getBoundingClientRect(); return [r.left, r.right] })()")
    assert_operator panel[0], :>=, 0
    assert_operator panel[1], :<=, 320
    assert_equal [ true ], evaluate_script("[document.documentElement.scrollWidth <= window.innerWidth]")
    heights = evaluate_script("[...document.querySelectorAll('.staff-queue .button')].map((button) => button.getBoundingClientRect().height)")
    assert heights.all? { it >= 44 }, "the name buttons are 44 pixels tall at least: #{heights}"
  end
end
