require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/accounts/test/support/player_records"
require_relative "../../app/domains/game/test/support/weekly_goals"
require_relative "../../app/domains/game/test/support/fortunes"

class HubFortunePanelTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include PlayerRecords
  include WeeklyGoals
  include Fortunes

  MONDAY = Time.utc(2026, 11, 2, 9)
  THURSDAY = Time.utc(2026, 11, 5, 9)

  setup { @player = accounts_players(:player) }

  def other(number, **attributes) = create_player(**{ steam_id: (76561197960700000 + number).to_s, persona_name: "Player#{number}" }.merge(attributes))

  def luck(player, z_score, week_start:)
    insert_fortunes!([ { player_id: player.id, week_start:, regular_packs: 1, actual_points: (z_score * 100).round,
      expected_points: 0, variance: 10_000, created_at: MONDAY, updated_at: MONDAY } ])
  end

  def this_week(time) = week_of(time)

  test "the hub panel chains the player to the neighbour on each side this week, with the gap to each" do
    4.times { |number| luck(other(number), 3.0 - number, week_start: this_week(THURSDAY)) }
    luck(@player, 0.5, week_start: this_week(THURSDAY))
    luck(@player, 4.0, week_start: nil)
    sign_in(@player)

    travel_to(THURSDAY) { get home_path(locale: :fr) }

    assert_response :success
    assert_select ".hub__aside section.fortune-panel" do
      assert_select ".panel.hub-linked h2 a.hub-linked__link[href=?]", fortune_register_path(locale: :fr), "Le Chattomètre"
      assert_select "a", 1
      assert_select "button, [role=group], turbo-frame", false
      assert_select ".fortune-chain__node", 3
      assert_select ".fortune-chain__node:nth-of-type(3).fortune-chain__node--own .fortune-chain__meta", /4ᵉ · /
      assert_select ".fortune-chain__link--ahead", /\A▲ \d+ points? à prendre\z/
      assert_select ".fortune-chain__link--behind", /\A▼ \d+ points? d’avance\z/
      assert_select ".fortune-chain__privileged", false
    end
    assert_select ".hub__aside .hub__phone-feed .live-strip"
  end

  test "the leader and the last one still see three players, on the side that has them" do
    3.times { |number| luck(other(number), 2.0 - number, week_start: this_week(THURSDAY)) }
    sign_in(@player)

    { 3.0 => [ 1, "behind" ], -3.0 => [ 3, "ahead" ] }.each do |z_score, (position, side)|
      Game::Fortune.where(player_id: @player.id).delete_all
      luck(@player, z_score, week_start: this_week(THURSDAY))

      travel_to(THURSDAY) { get home_path(locale: :en) }

      assert_select ".fortune-chain__node", 3
      assert_select ".fortune-chain__link--#{side}", 1
      assert_select ".fortune-chain > li:nth-child(#{position * 2 - 1}).fortune-chain__node--own"
    end
  end

  test "on Monday the panel shows only this week's board, never last week's winner" do
    last_week = this_week(MONDAY) - 7
    luck(other(1), 2.0, week_start: last_week)
    luck(@player, -1.0, week_start: last_week)
    luck(other(3, persona_name: "Hidden", visibility: :friends_only), 1.0, week_start: this_week(MONDAY))
    sign_in(@player)

    travel_to(MONDAY) { get home_path(locale: :fr) }

    assert_select ".fortune-panel" do
      assert_select ".fortune-panel__headline", /Aucune capsule ouverte cette semaine/
      assert_no_match(/Player1|Semaine passée/, css_select(".fortune-panel").text)
      assert_select ".fortune-chain__node", 1
      assert_select ".fortune-chain__name", "Membre discret"
      assert_select "a.hub-linked__link[href=?]", fortune_register_path(locale: :fr)
    end
  end

  test "a player with no standing sees the leaders without a link to their own, and a private player's index stays theirs" do
    luck(other(1), 1.0, week_start: this_week(THURSDAY))
    sign_in(@player)

    travel_to(THURSDAY) { get home_path(locale: :en) }
    assert_select ".fortune-chain__node--own, .fortune-chain__link--ahead", false
    assert_select ".fortune-panel__headline", /No capsule opened this week/

    @player.update!(visibility: :private)
    luck(@player, 1.0, week_start: this_week(THURSDAY))

    travel_to(THURSDAY) { get home_path(locale: :en) }
    assert_select ".fortune-chain__node--own", false
    assert_select ".fortune-panel__headline .fortune-index__value"
    assert_select ".fortune-chain__node", 1
  end
end
