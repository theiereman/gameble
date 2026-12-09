require "application_system_test_case"
require_relative "../support/catalog_seeds"
require_relative "../support/game_sets"
require_relative "../support/steam_sign_in"

# A player's own set: the new set journey through the editor, the free slots
# MES SETS counts, and MES SETS unfolding on the phone.
class CustomSetsTest < ApplicationSystemTestCase
  include CatalogSeeds
  include GameSets
  include SteamSignIn

  setup do
    @player = accounts_players(:player)
    @season, @cards = published_cards(5)
  end

  def sign_in(player)
    sign_in_browser(player.steam_id)
  end

  def title(index) = Catalog::CardText.find_by!(card_id: Catalog::CardSeason.find(@cards[index]).card_id, locale: "en").title

  def editor = find("dialog#custom-set-editor[open]")

  def toggle_of(title) = find(".custom-set-game__toggle[aria-label^='#{title},']")

  def chip(label) = find(".custom-set-editor__chips .filter-chip", text: label)

  def shown_titles = all(".custom-set-game .card__title").map { it.text.downcase }

  def create_set(name: "Mes favoris", cards: @cards.first(3))
    Game::CreateCustomSet.new.call(player: @player, name:, card_ids: Catalog::CardSeason.where(id: cards).order(:id).pluck(:card_id)).value!
  end

  test "a player names a set, searches and picks three games, one not owned, saves, and finds it in MES SETS" do
    hold_all(@player, [ @cards[1] ])
    sign_in(@player)
    visit library_path(locale: :en)

    within("section.custom-sets") do
      assert_text "Visible to you only · 0 / 5"
      find("button.new-set-tile", text: /new set\s+3 to 50 games · 5 sets at most/i).click
    end
    within(editor) do
      assert_selector ".modal__title", text: /\Anew set\z/i
      assert_selector "#custom-set-name:focus"
      fill_in "Set name", with: "Mes favoris"
      assert_selector "#custom-set-name-count", text: "11 / 40"
      fill_in "Search a game", with: "Seed"
      assert_selector ".custom-set-game", count: 5
      chip(/\Aowned\z/i).click
      assert_selector ".custom-set-game", count: 1
      assert_selector ".custom-set-game__toggle[aria-label='#{title(1)}, owned']"
      chip(/\Aall\z/i).click
      assert_selector ".custom-set-game", count: 5

      toggle_of(title(0)).click
      assert_selector ".custom-set-game__toggle[aria-label='#{title(0)}, not owned, in the set'][aria-pressed=true]"
      toggle_of(title(0)).send_keys(:arrow_right)
      assert_selector ".custom-set-game__toggle[aria-label^='#{title(1)},'][tabindex='0']:focus"
      toggle_of(title(1)).send_keys(:space)
      toggle_of(title(2)).click
      assert_selector ".custom-set-editor__count b", text: "3 games"
      assert_selector ".filter-chip", text: /\Aselected · 3\z/i
      chip(/selected/i).click
      assert_selector ".custom-set-game", count: 3
      assert_equal [ 0, 1, 2 ].map { title(it).downcase }, shown_titles
      click_on "Save"
    end

    assert_no_selector "dialog[open]"
    assert_current_path library_path(locale: :en)
    within("section.custom-sets") do
      assert_text "Visible to you only · 1 / 5"
      assert_selector "li:first-child > a.set-tile .set-tile__face--recto .set-tile__head", text: /Mes favoris\s+custom set · 3 games\s+1\/3/i
      assert_selector "li:last-child > button.new-set-tile"
    end
  end

  test "OBJECTIFS and MES SETS count against the free slots, and a bought custom set slot makes room for a sixth set" do
    5.times { Game::AddGoal.new.call(player: @player, custom_set: create_set(name: "Set #{it}").token).value! }
    sign_in(@player)
    visit library_path(locale: :en)
    assert_selector ".goals__count", text: "5 / 5"
    assert_selector ".custom-sets__note", text: "Visible to you only · 5 / 5 · remove a set to create another"
    assert_no_selector ".new-set-tile"

    Game::CapacitySlot.create!(player_id: @player.id, kind: "custom_set", bought: 1)
    create_set(name: "Set 5")
    visit library_path(locale: :en)
    assert_selector ".custom-sets__note", text: "Visible to you only · 6 / 6 · remove a set to create another"
    assert_selector "section.custom-sets a.set-tile", count: 6
  end

  test "on the phone MES SETS shows two sets and the new set tile, and Tout voir unfolds the others in place, focusing the third" do
    4.times { create_set(name: "Set #{it}") }
    sign_in(@player)
    visit library_path(locale: :fr)
    within("section.custom-sets") do
      assert_selector "a.set-tile", count: 4
      assert_no_selector ".custom-sets__unfold"
    end

    resize_to(390, 844)
    within("section.custom-sets") do
      assert_selector "a.set-tile", count: 2
      assert_equal [ "Set 0", "Set 1" ], all("a.set-tile .set-tile__face--recto .set-tile__name").map(&:text)
      find(".custom-sets__unfold", text: /\Aet 2 autres sets · tout voir\z/i).click
      assert_selector "a.set-tile", count: 4
      assert_no_selector ".custom-sets__unfold"
      assert_selector "ul.custom-sets__tiles > li:nth-child(3) > a.set-tile:focus"
      assert_selector "ul.custom-sets__tiles > li:last-child > button.new-set-tile"
    end
  end
end
