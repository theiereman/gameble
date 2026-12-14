require "test_helper"
require_relative "../support/active_titles"
require_relative "../support/steam_sign_in"
require_relative "../support/supporters"
require_relative "../../app/domains/accounts/test/support/player_records"
require_relative "../../app/domains/game/test/support/discoveries"

class HubBrotherhoodPanelTest < ActionDispatch::IntegrationTest
  include ActiveTitles
  include SteamSignIn
  include Supporters
  include PlayerRecords
  include Discoveries

  setup do
    freeze_time
    @player = accounts_players(:player)
  end

  def other(**attributes) = create_player(**{ steam_id: "76561197960800001", persona_name: "Explorer" }.merge(attributes))

  def discover_latest(player)
    game_first_discoveries(:common_card_one).update_columns(player_id: player.id, discovered_at: 12.minutes.ago)
  end

  def inventory = Game::GrandInventory.new(seasons: :all)

  def latest_card = I18n.with_locale(:fr) { inventory.latest_discovery.card }

  def show_hub
    sign_in(@player)
    get home_path(locale: :fr)
    assert_response :success
  end

  test "the panel opens the hub's side column, before the weekly mission: its title leads to La Confrérie, then the inventory's count and gauge" do
    discover_latest(other)

    show_hub

    found, total = inventory.found_count, inventory.total
    assert_select ".hub__aside > section.brotherhood-panel:first-child + #community-goal"
    assert_select "section.panel.brotherhood-panel.hub-linked[aria-labelledby=brotherhood-panel-title]" do
      assert_select "h2#brotherhood-panel-title.hub-section-title a.hub-linked__link[href=?]", grand_inventory_path(locale: :fr), "La Confrérie"
      assert_equal [ "Inventaire", "Poste actuel" ], css_select(".brotherhood-panel__entry h3.brotherhood-panel__label").map(&:text)
      assert_select ".brotherhood-panel__count[aria-hidden=true]", "#{found} / #{total}"
      assert_select ".visually-hidden", I18n.t("pages.home.brotherhood.spoken", count: found, found:, total:, locale: :fr)
      assert_select ".gauge[aria-hidden=true] .gauge__segment--lit", GaugeComponent.lit(found, total)
      assert_select "a", 1
      assert_select ".card", false
      assert_select "[style]", false
    end
  end

  test "the latest discovery by a public player shows the game's art, its title, the player unlinked and how long ago" do
    discover_latest(other)
    card = latest_card

    show_hub

    assert_select ".brotherhood-panel__latest" do
      assert_select "img.brotherhood-panel__thumb[src=?][alt='']", card.image_url
      assert_select ".visually-hidden", "Dernière découverte :"
      assert_select ".brotherhood-panel__main", card.title
      assert_select ".brotherhood-panel__by", "par Explorer"
      assert_select "time.brotherhood-panel__age", "il y a 12 min"
      assert_select "a", false
    end
    assert_select ".brotherhood-panel__empty", false
  end

  test "a latest discoverer since banned reads as the anonymous name" do
    discover_latest(accounts_players(:banned))

    show_hub

    assert_select ".brotherhood-panel__by .player-name--anonymous", "Un joueur anonyme"
  end

  %i[friends_only private].each do |visibility|
    test "a #{visibility} latest discoverer is named, as on every La Confrérie line" do
      discover_latest(other(visibility:))

      show_hub

      assert_select ".brotherhood-panel__by span.player-name", "Explorer"
    end
  end

  test "with nothing discovered yet the panel keeps its shape: a zero count, an unlit gauge and the empty line" do
    forget_discoveries!

    show_hub

    total = inventory.total
    assert_select ".brotherhood-panel__count", "0 / #{total}"
    assert_select ".brotherhood-panel .gauge__segment--lit", false
    assert_select ".brotherhood-panel__empty", "Aucune carte découverte pour l'instant."
    assert_select ".brotherhood-panel__latest", false
  end

  test "the latest pioneer carries the VIP badge after their name when a supporter, none otherwise" do
    explorer = other
    discover_latest(explorer)

    show_hub
    assert_select ".brotherhood-panel__by .supporter-badge", 0

    grant_supporter(explorer)
    show_hub
    assert_select ".brotherhood-panel__by .player-name-group span.player-name + .supporter-badge--compact", "VIP"
  end

  def wear_archives_post(player, grade:, sets:)
    wear_post(player, service: "archives", grade:)
    complete_sets(player, sets, reached_at: 1.day.ago)
  end

  test "a graded player in the seat race reads their post, its service and the gap to the first" do
    wear_archives_post(accounts_players(:administrator), grade: 3, sets: 5)
    wear_archives_post(@player, grade: 3, sets: 2)

    show_hub

    assert_select ".brotherhood-panel__org" do
      assert_select ".brotherhood-panel__avatar"
      assert_select ".brotherhood-panel__post", "Archiviste · Archives"
      assert_select ".brotherhood-panel__race", "à 3 sets complétés du 1er"
      assert_select ".brotherhood-panel__count", "2 / 5"
      assert_select ".brotherhood-panel__race-gauge .gauge__segment--lit", GaugeComponent.lit(2, 5)
      assert_select ".brotherhood-panel__rank", "2e"
      assert_select "a", false
    end
  end

  test "the leader of the seat race reads their lead over the second" do
    wear_archives_post(accounts_players(:administrator), grade: 3, sets: 2)
    wear_archives_post(@player, grade: 3, sets: 5)

    show_hub

    assert_select ".brotherhood-panel__race", "3 sets complétés d'avance sur le 2e"
    assert_select ".brotherhood-panel__org .brotherhood-panel__count", "5 / 5"
    assert_select ".brotherhood-panel__race-gauge .gauge__segment--lit", GaugeComponent::SEGMENTS
    assert_select ".brotherhood-panel__rank", "1er"
  end

  test "a seat holder reads the seat's title" do
    wear_archives_post(@player, grade: 3, sets: 2)
    seat!("archives", 1, @player)

    show_hub

    assert_select ".brotherhood-panel__post", "Direction des Archives · Archives"
  end

  test "a player without a grade reads Sans poste and no gap" do
    show_hub

    assert_select ".brotherhood-panel__post", "Sans poste"
    assert_select ".brotherhood-panel__race, .brotherhood-panel__race-gauge, .brotherhood-panel__rank, .brotherhood-panel__org .brotherhood-panel__count", false
  end

  test "a player below grade 3 reads their post and no gap" do
    wear_archives_post(@player, grade: 2, sets: 1)

    show_hub

    assert_select ".brotherhood-panel__post", "Archiviste junior · Archives"
    assert_select ".brotherhood-panel__race, .brotherhood-panel__race-gauge, .brotherhood-panel__rank", false
  end

  test "the head counts the active members, with no trend after a week at zero" do
    wear_post(@player)

    show_hub

    assert_select ".brotherhood-panel__members", "1 membre"
    assert_select ".brotherhood-panel__members .brotherhood-week__trend", false
  end

  test "the head counts the active members with the week's trend" do
    claim_bonus_days(@player, 1, last: 8.days.ago.to_date)
    claim_bonus_days(other, 1)

    show_hub

    assert_select ".brotherhood-panel__members", /\A2 membres/
    assert_select ".brotherhood-panel__members .brotherhood-week__trend--up [aria-hidden=true]", "▲ +100 %"
  end
end
