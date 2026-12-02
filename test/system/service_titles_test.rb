require "application_system_test_case"
require_relative "../support/active_titles"
require_relative "../support/holdings"
require_relative "../support/steam_sign_in"

# A member's post shows beside their name on every screen that names them.
class ServiceTitlesTest < ApplicationSystemTestCase
  include ActiveTitles
  include Holdings
  include SteamSignIn

  test "a visitor reads the junior archivist's post on a French public profile after the job runs" do
    member = accounts_players(:player)
    member.update_columns(persona_name: "Léa")
    claim_days(member, 14)
    complete_sets(member, 1)

    Game::GradeMembersJob.perform_now
    visit brother_path(locale: :fr, token: member.token)

    assert_selector ".profile-band .profile-title", text: "Archiviste junior"
  end

  test "a member reads their own post in the feed and the settings, and their friend's in a trade and on the friend's profile" do
    hugo = accounts_players(:player)
    lea = accounts_players(:moderator)
    hugo.update!(persona_name: "Hugo")
    lea.update!(persona_name: "Lea")
    low, high = [ hugo.id, lea.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
    wear_post(hugo)
    wear_post(lea, service: "bourse", grade: 3)
    portal = catalog_card_seasons(:portal_one).id
    depths = catalog_card_seasons(:rare_card_one).id
    hold(hugo, portal, 1)
    hold(lea, depths, 1)
    Game::ProposeTrade.new.call(player: lea, recipient: hugo, offer: { depths => 1 }, request: { portal => 1 }).value!
    create_pack(hugo, cards: [ fixture_tier_ids[3] ] * 5)
    Game::OpenPack.new.call(player: hugo).value!
    sign_in_browser(hugo.steam_id, locale: :fr)

    visit feed_path(locale: :fr)
    assert_selector ".feed__who .profile-title", text: /\AArchiviste junior\z/i

    visit trades_path(locale: :fr)
    assert_selector ".trade-side--friend .profile-title", text: "Comptable"

    visit friend_profile_path(locale: :fr, token: lea.token)
    assert_selector ".friend-profile__head .profile-title", text: "Comptable"

    visit settings_path(locale: :fr)
    assert_selector ".settings-summary .profile-title", text: "Archiviste junior"
  end
end
