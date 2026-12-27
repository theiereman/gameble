require "test_helper"
require "support/game_packs"

class Game::PackKindsTest < ActiveSupport::TestCase
  include GamePacks

  SIZES = { "regular" => 5, "bonus" => 3, "reward" => 5, "duel" => 3, "pixel" => 3, "war" => 3, "daily_mission" => 3,
    "weekly_mission" => 3, "referral" => 5 }.freeze

  setup { @player = accounts_players(:player) }

  test "a pack of every kind opens, from the reserve its kind belongs to" do
    assert_equal SIZES.keys.sort, Game::Pack.kinds.keys.sort, "a kind was added without a size here"

    Game::Pack.kinds.each_key do |kind|
      pack = create_pack(@player, kind:, cards: Array.new(SIZES.fetch(kind), catalog_card_seasons(:portal_one).id), available_at: 1.minute.ago)
      reserve = Game::Reserve::KINDS.find { |_, kinds| kinds.include?(kind) }&.first
      assert reserve, "#{kind} sits in no reserve"

      opened = Game::OpenPack.new.call(player: @player, reserve:, token: pack.token)

      assert opened.success?, "a #{kind} pack did not open: #{opened.failure.inspect}"
      assert_equal [ kind, SIZES.fetch(kind) ], [ opened.value!.kind, opened.value!.card_season_ids.size ]
    end
  end

  %w[war daily_mission weekly_mission referral].each do |kind|
    test "the #{kind} kind waits in the special reserve" do
      assert_includes Game::Reserve::KINDS.fetch("special"), kind
      assert_not_includes Game::Reserve::KINDS.fetch("standard"), kind
    end
  end
end
