require "application_system_test_case"
require_relative "../support/game_packs"
require_relative "../../app/domains/accounts/test/support/player_records"

# The Flukeometer's period and order switches re-read the register in place.
class FortuneRegisterTest < ApplicationSystemTestCase
  include GamePacks
  include PlayerRecords

  setup do
    8.times do |number|
      player = stranger(number)
      create_pack(player, cards: [ fixture_tier_ids[number % 3] ] * 5)
      Game::OpenPack.new.call(player:).value!
    end
  end

  test "a period switch re-reads the overview and the board in place, keeping the scroll and advancing the address" do
    resize_to(1280, 480)
    visit fortune_register_path(locale: :en)
    assert_selector ".register__periods a[aria-current=true]", text: /\Athis week\z/i
    execute_script("window.scrollTo(0, 40)")
    eventually("the page should scroll") { evaluate_script("window.scrollY") == 40 }
    execute_script("document.querySelector('section.register').dataset.kept = ''")

    find(".register__periods a", text: /\Atotal\z/i).click

    assert_selector ".register__periods a[aria-current=true]", text: /\Atotal\z/i
    assert_selector ".register__summary", text: /members ranked/i
    eventually("the address should name the period") { current_url.include?("period=all_time") }
    assert_selector "section.register[data-kept]"
    assert_equal 40, evaluate_script("window.scrollY")
  end
end
