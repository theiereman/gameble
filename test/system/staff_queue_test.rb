require "application_system_test_case"
require_relative "../support/exact_viewport"
require_relative "../support/squad_fixtures"
require_relative "../support/steam_sign_in"

# The staff slot of the top bar: its count moves without a reload, a name is settled from its list, and it fits a narrow phone.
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

  def count_is(count) = assert_selector "#staff-queue-count", exact_text: count.to_s

  def open_queue
    find(".staff-queue__button").click
    assert_selector "#staff-queue-panel:popover-open"
  end

  test "the count follows the queue live and a name is kept from the list, the focus moving on" do
    other = @world.full_squad
    other.update_columns(name_review: "unchecked", name_review_at: 1.hour.ago)
    sign_in_browser(@moderator.steam_id)
    visit friends_path(locale: :en)
    count_is 2
    assert_selector "turbo-cable-stream-source[connected]", visible: :all

    open_queue
    within("#staff-queue-panel") do
      assert_selector ".staff-queue__row", count: 2
      assert_selector ".staff-queue__kind", text: "Squad name not checked"
      click_on "KEEP THE NAME", match: :first
      assert_selector ".staff-queue__row", count: 1
      assert_selector ".staff-queue__text", text: other.name
    end
    count_is 1
    assert_equal "clear", @squad.reload.name_review

    @world.private_squad.update_columns(name_review: "flagged", name_review_at: Time.current)
    StaffQueueJob.perform_now
    count_is 2
    within("#staff-queue-panel") { assert_selector ".staff-queue__row", count: 2 }
  end

  test "the slot and its list fit 320 pixels, with targets of 44 pixels, at double text size" do
    sign_in_browser(@moderator.steam_id)
    viewport(320, 568)
    visit friends_path(locale: :en)
    page.execute_script("document.documentElement.style.fontSize = '200%'")
    count_is 1

    box = evaluate_script("(() => { const r = document.querySelector('.staff-queue__button').getBoundingClientRect(); return [r.left, r.right, r.width, r.height] })()")
    assert_operator box[0], :>=, 0
    assert_operator box[1], :<=, 320
    assert_operator box[2], :>=, 44
    assert_operator box[3], :>=, 44
    assert_equal [ true ], evaluate_script("[document.documentElement.scrollWidth <= window.innerWidth]")

    open_queue
    panel = evaluate_script("(() => { const r = document.querySelector('#staff-queue-panel').getBoundingClientRect(); return [r.left, r.right] })()")
    assert_operator panel[0], :>=, 0
    assert_operator panel[1], :<=, 320
    heights = evaluate_script("[...document.querySelectorAll('#staff-queue-panel .button')].map((button) => button.getBoundingClientRect().height)")
    assert heights.all? { it >= 44 }, "the name buttons are 44 pixels tall at least: #{heights}"
  end
end
