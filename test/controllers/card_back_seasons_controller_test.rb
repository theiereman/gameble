require "test_helper"
require_relative "../support/game_sets"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/catalog/test/support/season_records"
require_relative "../../app/domains/catalog/test/support/catalog_sets"
require_relative "../../app/domains/game/test/support/player_states"
require_relative "../../app/domains/game/test/support/set_tiers"
require_relative "../../app/domains/game/test/support/cosmetics"
require_relative "../../app/domains/game/test/support/game_packs"

class CardBackSeasonsControllerTest < ActionDispatch::IntegrationTest
  include GameSets
  include SteamSignIn
  include SeasonRecords
  include CatalogSets
  include PlayerStates
  include SetTiers
  include Cosmetics
  include GamePacks

  BACK = "set-theme-roguelike".freeze

  setup do
    @player = accounts_players(:player)
    tiers = { novice: 1, apprentice: 2, adept: 3, complete: 5 }
    @first = insert_set([], tiers, key: "roguelike", season: catalog_seasons(:one))
    @second = insert_set([], tiers, key: "roguelike", season: published_season!(number: 2))
    unlock_card_back!(@player, BACK)
    sign_in(@player)
  end

  def reach(set_id, reached_by: "trade")
    record_set_tier!(@player, set_id, "adept", reached_by:, reached_at: Time.current)
  end

  def stored = player_state_values(@player, :active_card_back, :active_card_back_season)

  test "a back earned in two seasons offers a mark per season and stamps the one it wears" do
    reach(@first)
    reach(@second, reached_by: "allocation")
    patch personalization_back_path(locale: :en), params: { back: BACK, season: 1 }

    get me_path(locale: :en)

    assert_equal [ BACK, 1 ], stored
    assert_select ".back-picker__tile--active[data-key='#{BACK}']" do
      assert_select ".back-picker__seasons[role=group][aria-label='Season mark'] button.back-picker__season", 2
      assert_select "button.back-picker__season[aria-pressed=true][aria-label='Equip Roguelike with the mark of season 1']", "S1"
      assert_select "button.back-picker__season[aria-pressed=false]", "S2"
      assert_select ".back-picker__stamp.season-mark:not([hidden])", "S1"
      assert_select ".back-picker__stamp.season-mark[hidden]", "S2"
    end
    assert_select ".back-picker__strip .back-picker__sentence", "Earned at the Adept tier of the Roguelike set · seasons 1 and 2"
    assert_select "[style]", false
  end

  test "an active back worn with no season mark stamps none, even once earned in two seasons" do
    reach(@first)
    reach(@second, reached_by: "allocation")
    patch personalization_back_path(locale: :en), params: { back: BACK }
    forget_card_back_season!(@player)

    get me_path(locale: :en)

    assert_nil stored.last
    assert_select ".back-picker__season[aria-pressed=true]", false
    assert_select ".back-picker__stamp:not([hidden])", false
  end

  test "choosing another season of the active back changes the mark" do
    reach(@first)
    reach(@second, reached_by: "allocation")
    patch personalization_back_path(locale: :en), params: { back: BACK, season: 1 }

    patch personalization_back_path(locale: :en), params: { back: BACK, season: 2 }

    assert_redirected_to me_path
    assert_equal [ BACK, 2 ], stored
  end

  test "a back earned once shows no mark choice and no stamp" do
    reach(@first)
    patch personalization_back_path(locale: :en), params: { back: BACK }

    get me_path(locale: :en)

    assert_equal [ BACK, nil ], stored
    assert_select ".back-picker__seasons", false
    assert_select ".season-mark", false
  end

  test "a forged season is refused and the choice does not change" do
    reach(@first)
    reach(@second, reached_by: "allocation")
    patch personalization_back_path(locale: :en), params: { back: BACK, season: 1 }

    patch personalization_back_path(locale: :en), params: { back: BACK, season: 9 }

    assert_response :see_other
    assert_equal "You did not earn this card back in that season.", flash[:alert]
    assert_equal [ BACK, 1 ], stored
  end

  test "the booster screen of an opened pack carries the season its back wore" do
    pack = create_pack_row!(player_id: @player.id, kind: "regular", season_id: catalog_seasons(:one).id, card_season_ids: Array.new(5, catalog_card_seasons(:portal_one).id),
      available_at: 1.minute.ago, opened_at: 1.minute.ago, card_back: BACK, card_back_season: 2)

    get booster_path(locale: :en, pack: pack.token)

    assert_select "template[data-booster-target=pack][data-card-back='#{BACK}'][data-card-back-season='2']"
  end

  test "a pack opened with a back that wore no season carries none" do
    pack = create_pack_row!(player_id: @player.id, kind: "regular", season_id: catalog_seasons(:one).id, card_season_ids: Array.new(5, catalog_card_seasons(:portal_one).id),
      available_at: 1.minute.ago, opened_at: 1.minute.ago, card_back: BACK)

    get booster_path(locale: :en, pack: pack.token)

    assert_select "template[data-booster-target=pack]:not([data-card-back-season])"
  end
end
