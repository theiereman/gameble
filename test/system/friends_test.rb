require "application_system_test_case"
require_relative "../support/catalog_seeds"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/holdings"
require_relative "../../app/domains/accounts/test/support/moderation_records"

class FriendsTest < ApplicationSystemTestCase
  include CatalogSeeds
  include SteamSignIn
  include Friendships
  include Holdings
  include ModerationRecords

  setup do
    @player = accounts_players(:player)
    @friend = accounts_players(:moderator)
    @friend.update_columns(persona_name: "Lea", visibility: "friends_only")
    make_friends(@player, @friend)
    season = publish_sets_draft
    Catalog::CardSeasonFacts.call.where(season_id: season.id).order(rarity: :desc, id: :asc).limit(4).pluck(:id).each do |id|
      hold(@friend, id)
    end
    mock_steam_sign_in(@player.steam_id)
  end

  def sign_in
    sign_in_browser
    visit friends_path(locale: :en)
  end

  test "a player opens a friend's profile, sees no showcase and reports it from its more-actions menu, then removes the friend from that menu after a confirmation that can be cancelled" do
    sign_in

    within(".friends__friend", text: "Lea") { click_on "Lea" }

    within("dialog#friend-#{@friend.token}[open]") do
      assert_selector ".friend-profile__name", text: "Lea"
      assert_no_selector ".friend-profile__showcase"
      assert_selector "a.button--primary[href='#{new_trade_path(locale: :en, friend: @friend.token)}']", text: /\Atrade\z/i
      assert_no_button "Report"
      find("button.friends__more-button[aria-label='More actions for Lea']").click
      assert_selector ".friends__menu:popover-open", text: /report.*remove/im
      click_on "Report"
    end
    within("dialog#report-dialog-#{@friend.token}[open]") { find(".modal__close").click }
    assert_no_selector "dialog#report-dialog-#{@friend.token}[open]"
    assert_selector "dialog#friend-#{@friend.token}[open] button.friends__more-button[aria-label='More actions for Lea']:focus"

    within("dialog#friend-#{@friend.token}[open]") do
      find("button.friends__more-button").click
      click_on "Report"
    end
    within("dialog#report-dialog-#{@friend.token}[open]") do
      choose "Harassment"
      click_on "SEND THE REPORT"
    end

    assert_current_path friends_path(locale: :en)
    assert_selector ".toast", text: /moderation team will review this profile/i
    assert_equal 1, report_count_between(reporter: @player, reported: @friend)

    visit friends_path(locale: :en)

    within(".friends__friend", text: "Lea") do
      assert_no_button "Remove"
      find("button.friends__more-button[aria-label='More actions for Lea']").click
      assert_selector ".friends__menu:popover-open"
      click_on "Remove"
    end
    within("dialog#remove-friend-#{@friend.token}[open]") do
      assert_selector ".modal__title", text: /\Aremove lea\?\z/i
      click_on "Cancel"
    end
    assert_no_selector "dialog[open]"
    assert_no_selector ".friends__menu:popover-open"
    assert_selector ".friends__friend button.friends__more-button[aria-label='More actions for Lea']:focus"

    within(".friends__friend", text: "Lea") do
      find("button.friends__more-button").click
      click_on "Remove"
    end
    within("dialog#remove-friend-#{@friend.token}[open]") { click_on "Remove" }

    assert_selector ".toast", text: "Lea is no longer one of your friends."
    assert_no_selector ".friends__friend"
    assert_not Game::FriendshipBetween.call(@player, @friend)
  end
end
