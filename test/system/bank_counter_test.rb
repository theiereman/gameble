require "application_system_test_case"
require_relative "../support/game_packs"
require_relative "../support/steam_sign_in"

class BankCounterSystemTest < ApplicationSystemTestCase
  include GamePacks
  include SteamSignIn

  PHONE = [ 390, 844 ].freeze

  test "the Capsule tab's icon sits level with the other tabs' while the badge shows" do
    player = accounts_players(:player)
    create_pack(player)
    sign_in_browser(player.steam_id)
    resize_to(*PHONE)

    assert_selector ".tab-bar__capsules .tab-bar__badge"
    tops = page.evaluate_script("Array.from(document.querySelectorAll('.tab-bar__icon'), (icon) => icon.getBoundingClientRect().top)")

    assert_equal 1, tops.uniq.size
  end
end
