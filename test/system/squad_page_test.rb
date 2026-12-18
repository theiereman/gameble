require "application_system_test_case"
require_relative "../support/exact_viewport"
require_relative "../support/squad_fixtures"
require_relative "../support/steam_sign_in"

class SquadPageTest < ApplicationSystemTestCase
  include ExactViewport
  include SquadFixtures
  include SteamSignIn

  setup do
    @founder = accounts_players(:player)
    @recruit = stranger(1)
    @recruit.update!(persona_name: "Recruit")
  end

  test "a player founds a squad, a second joins in one click, the leader hands over from the member's dialog then leaves, and the dissolved squad answers 404" do
    sign_in_browser(@founder.steam_id)
    visit squads_path(locale: :en)
    assert_text "No public squad yet."
    click_on "Found a squad"
    within("dialog#squad-founding-sheet[open]") do
      fill_in "Squad name", with: "Night Watch"
      assert_selector ".squad-form__counter", text: "11 / 24"
      click_on "Create"
    end
    assert_selector ".squad__name", text: "Night Watch"
    assert_selector ".war-roster__table tbody tr", count: 1
    squad_path_now = current_path
    squad = Game::Squads::SquadByToken.call(squad_path_now.split("/").last)
    Game::Squads::RecordNameReview.new.call(squad_token: squad.token, name_key: squad.name_key, result: :ok).value!

    using_session("recruit") do
      sign_in_browser(@recruit.steam_id)
      visit squads_path(locale: :en)
      within(".squads__row", text: "Night Watch") { click_on "Join" }
      assert_selector ".squad__name", text: "Night Watch"
      assert_selector ".war-roster__table tbody tr", count: 2
    end

    visit squad_path_now
    assert_selector ".war-roster__table tbody tr", count: 2
    click_on "Recruit"
    within("dialog#squad-member-#{@recruit.token}[open]") { click_on "Make leader" }
    within("dialog#squad-leadership-#{@recruit.token}[open]") { click_on "Make leader" }
    assert_selector ".toast", text: /new leader/i
    open_tab "Settings"
    click_on "Leave the squad"
    within("dialog[open]") { click_on "Leave" }
    assert_current_path squads_path(locale: :en)

    using_session("recruit") do
      visit squad_path_now
      open_tab "Settings"
      click_on "Leave the squad"
      within("dialog[open]") { click_on "Leave" }
      assert_current_path squads_path(locale: :en)
    end

    visit squad_path_now
    assert_selector "h1", text: /this squad does not exist/i
  end

  test "the directory lists a free squad before a full one, hides a private one, joins in one click and tells a member their squad" do
    world = build_squad_world
    sign_in_browser(@recruit.steam_id)
    visit squads_path(locale: :en)

    assert_selector ".squads__row", count: 2
    assert_selector ".squads__row:first-child .squads__name", text: "Les Veilleurs"
    assert_selector ".squads__row:last-child", text: "Full"
    assert_no_text "Cercle Secret"

    within(".squads__row", text: "Les Veilleurs") { click_on "Join" }
    assert_current_path squad_path(locale: :en, token: world.public_squad.token)

    visit squads_path(locale: :en)
    assert_selector ".squads__line", text: "You are in Les Veilleurs."
    assert_no_button "Join"
  end

  test "the squad page, the directory and the founding sheet read at 320 px and at 200 % text" do
    world = build_squad_world
    sign_in_browser(@founder.steam_id)
    viewport(320, 700)

    [ squads_path(locale: :en), squad_path(locale: :en, token: world.public_squad.token), squad_record_path(locale: :en, token: world.public_squad.token) ].each do |path|
      visit path
      assert_selector "main"
      assert_no_horizontal_scroll
      execute_script("document.documentElement.style.fontSize = '200%'")
      assert_no_horizontal_scroll
      assert_tabs_inside_viewport if path.include?("/squads/")
      execute_script("document.documentElement.style.fontSize = ''")
    end

    visit squads_path(locale: :en)
    click_on "Found a squad"
    assert_selector "dialog#squad-founding-sheet[open]"
    execute_script("document.documentElement.style.fontSize = '200%'")
    assert_no_horizontal_scroll
  ensure
    viewport(*SCREEN_SIZE)
  end

  private

  def assert_no_horizontal_scroll
    eventually("the page should not scroll sideways") { evaluate_script("document.documentElement.scrollWidth <= window.innerWidth") }
  end

  def assert_tabs_inside_viewport
    eventually("every tab should sit inside the viewport") do
      evaluate_script("[...document.querySelectorAll('.squad__tabs .tabs__tab')].every((tab) => { const box = tab.getBoundingClientRect(); return box.left >= 0 && box.right <= window.innerWidth })")
    end
  end

  # Turbo plays a view transition after a tab's frame visit has drawn, and a click during it is lost.
  def open_tab(name)
    execute_script("window.tabVisited = new Promise((done) => addEventListener('turbo:load', done, { once: true }))")
    click_on name
    evaluate_async_script("window.tabVisited.then(() => arguments[0]())")
  end
end
