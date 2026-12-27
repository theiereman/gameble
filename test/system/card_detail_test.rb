require "application_system_test_case"
require_relative "../support/catalog_seeds"
require_relative "../support/game_packs"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/holdings"
require_relative "../../app/domains/catalog/test/support/catalog_sets"

# A card's window over the screen it was opened from: the address stays, ◀ ▶
# step through the grid across its pages, Escape gives the focus back to the
# link; a visit to a card's address lands on its album with the window open.
class CardDetailTest < ApplicationSystemTestCase
  include CatalogSeeds
  include SteamSignIn
  include Holdings
  include CatalogSets

  PHONE = [ 390, 844 ].freeze

  def sign_in(player)
    sign_in_browser(player.steam_id)
  end

  def members(season, key)
    set_members(season, key)
  end

  def slug(id) = Catalog::CardFacts.call.find(Catalog::CardSeasonFacts.call.find(id).card_id).slug

  def title(id) = Catalog::CardTextFacts.call.find_by!(card_id: Catalog::CardSeasonFacts.call.find(id).card_id, locale: "en").title

  def in_set_path(id, season) = "/en/cards/#{slug(id)}/seasons/#{season.number}?set_key=horror&set_kind=theme"

  def window = "dialog#card-window-dialog[open]"

  # Waits for the focus to be on an element matching `selector`.
  def assert_focused(selector)
    page.document.synchronize(Capybara.default_max_wait_time) do
      focused = evaluate_script("document.activeElement?.outerHTML.slice(0, 120)")
      raise Capybara::ExpectationNotMet, "focus on #{focused}, not #{selector}" unless evaluate_script("document.activeElement?.matches(#{selector.to_json})")
    end
  end


  def assert_art_loader_only_while_drawing
    art = ".card-detail .card__art"
    assert_selector "#{art}[data-art=failed] .card__missing", text: "IMAGE UNAVAILABLE"
    assert_no_selector "#{art} .card__loader"

    page.execute_script("delete document.querySelector(#{art.to_json}).dataset.art")
    assert_selector "#{art} .card__loader", text: "LOADING"

    page.execute_script("document.querySelector(#{art.to_json}).dataset.art = 'drawn'")
    assert_no_selector "#{art} .card__loader"
  end

  test "on a phone: the window opens over the album, ▶ steps through it, Escape gives the focus back; a card's address opens the same window" do
    season = publish_sets_draft
    player = accounts_players(:player)
    ids = members(season, "horror")
    ids.first(6).each { hold(player, it) }
    sign_in(player)
    page.driver.browser.manage.window.resize_to(*PHONE)
    grid_path = library_set_path(locale: :en, kind: "theme", key: "horror")

    visit grid_path
    find(".collection-grid > li:nth-child(4) a.card-link").click

    assert_selector "#{window} .card-detail h2", text: title(ids[3])
    assert_current_path grid_path
    assert_focused ".card-detail h2"
    assert_selector ".card-detail__position", text: "4 / 16 · SWIPE TO BROWSE"
    assert_selector "#{window} .card-window__foot .keypad__group .button", minimum: 3
    foot = evaluate_script("document.querySelector('.card-window__foot').getBoundingClientRect().bottom")
    assert_operator foot, :<=, evaluate_script("window.innerHeight")
    assert_art_loader_only_while_drawing

    find(".card-detail__nav--next").click
    assert_selector ".card-detail__position", text: "5 / 16 ·"
    assert_selector "#{window} .card-detail h2", text: title(ids[4])
    assert_no_selector "html[data-sub-view-step]", visible: :all
    assert_current_path grid_path

    page.send_keys(:escape)
    assert_no_selector window
    assert_focused ".collection-grid > li:nth-child(4) a.card-link"

    visit in_set_path(ids[1], season)
    assert_current_path grid_path
    assert_selector "#{window} .card-detail h2", text: title(ids[1])
    find(".card-window__close").click
    assert_no_selector window
    page.refresh
    assert_selector ".collection-grid"
    assert_no_selector window
  end

  test "◀ ▶ walk a filtered collection across its pages, a step from the keyboard keeps the focus on its control, and a link out of the window closes it" do
    publish_sets_draft
    sign_in(accounts_players(:player))
    visit library_cards_path(locale: :en, state: %w[missing], genre: %w[roguelike], q: "seed")
    find(".collection-grid > li:nth-child(60) a.card-link").click

    assert_selector "#{window} .card-detail__position", text: "60 / 83", visible: :all
    find(".card-detail__nav--next").execute_script("this.focus()")
    find(".card-detail__nav--next").send_keys(:enter)
    assert_selector "#{window} .card-detail__position", text: "61 / 83", visible: :all
    assert_focused ".card-detail__nav--next"

    find(".card-detail__sets a", match: :first).click
    assert_current_path %r{\A/en/library/}
    assert_selector "#set-album-heading"
    assert_no_selector window
  end
end
