require "test_helper"
require_relative "../support/squad_fixtures"
require_relative "../support/steam_sign_in"

# The Brotherhood's Squads tab: every live squad ranked, the first three on the podium, a seat offered where one is free.
class BrotherhoodSquadsTabTest < ActionDispatch::IntegrationTest
  include SquadFixtures
  include SteamSignIn

  setup do
    @world = build_squad_world
    @dawn = found_squad("Aube", [ stranger(1) ], "public")
  end

  def podium_names = css_select(".squad-board__step .squad-board__name").map { it.text.strip }

  def join_forms = css_select(".squad-board form[action]").map { it["action"] }

  test "a visitor reads the podium and the table with the squads' names unlinked and no seat offered" do
    get grand_inventory_path(locale: :en, tab: "squads")

    assert_response :success
    assert_select "nav.tabs span.tabs__tab--current", "Squads"
    assert_select "#squad-board-heading", "Squad leaderboard 4"
    assert_equal [ "Aube", "Cercle Secret", "Garde Pleine" ], podium_names
    assert_select ".squad-board__step--1 svg.crest--size-96"
    assert_select ".squad-board__table tbody tr", 1 do
      assert_select ".squad-board__rank", "4"
      assert_select "span.squad-board__name", "Les Veilleurs"
      assert_equal [ "4/5", "0", "0" ], css_select("td.squad-board__figure").map { it.text.strip }
    end
    assert_select ".squad-board a.squad-board__name", false
    assert_empty join_forms
    assert_select ".squad-board a[href=?]", squads_path(locale: :en), false
  end

  test "a player in no squad gets a Join button in each public squad with a seat, a tag on the full and the private ones" do
    sign_in accounts_players(:player)

    get grand_inventory_path(locale: :fr, tab: "squads")

    assert_equal [ squad_join_path(locale: :fr, token: @dawn.token), squad_join_path(locale: :fr, token: @world.public_squad.token) ], join_forms
    assert_select ".squad-board__step--2 .squad-board__tag", "Sur invitation"
    assert_select ".squad-board__step--3 .squad-board__tag", "Complète"
    assert_select ".squad-board a.squad-board__name[href=?]", squad_path(locale: :fr, token: @world.public_squad.token), "Les Veilleurs"
    assert_select ".squad-board a.button--link[href=?]", squads_path(locale: :fr), "Annuaire des escouades"
  end

  test "a member's own squad is marked and no seat is offered to them" do
    sign_in @world.public_members.second

    get grand_inventory_path(locale: :en, tab: "squads")

    assert_empty join_forms
    assert_select ".squad-board__row--own .squad-board__tag--own", "Your squad"
    assert_select ".squad-board__tag--own", 1
  end

  test "the old inventory addresses lead to the brotherhood ones for good, the rest of the path and the query kept" do
    {
      "/fr/inventory" => "/fr/brotherhood",
      "/en/inventory?tab=chart" => "/en/brotherhood?tab=chart",
      "/fr/inventory/pioneers?seasons=week&page=2" => "/fr/brotherhood/pioneers?seasons=week&page=2",
      "/en/inventory/franchise/seed-legends" => "/en/brotherhood/franchise/seed-legends"
    }.each do |old, new|
      get old

      assert_response :moved_permanently
      assert_equal "http://www.example.com#{new}", response.location, old
    end
  end
end
