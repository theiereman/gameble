require "application_system_test_case"
require_relative "../support/feed_reactions"
require_relative "../support/steam_sign_in"

class SquadCrestBesideNameTest < ApplicationSystemTestCase
  include FeedReactions
  include SteamSignIn

  setup do
    @author = accounts_players(:player)
    @author.update!(persona_name: "Hugo")
    Game::Squads::CreateSquad.new.call(player: @author, name: "Night Watch").value!
    feed_entry_of(@author, at: 1.hour.ago)
    @reader = accounts_players(:moderator)
  end

  test "the small crest sits before a member's name on a feed entry and the profile shows the crest beside the squad's name" do
    sign_in_browser(@reader.steam_id)

    visit feed_path(locale: :en)
    assert_selector ".feed__who .player-name-crested svg.crest--size-16 + a.feed__name", text: "Hugo"

    visit brother_path(locale: :en, token: @author.token)
    assert_selector ".profile-band__squad svg.crest--size-24 + a.profile-band__squad-name", text: "Night Watch"
    assert_equal 24, evaluate_script("document.querySelector('.profile-band__squad .crest').getBoundingClientRect().width")
  end
end
