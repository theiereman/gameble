require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/presences"
require_relative "../support/decks"
require_relative "../../app/domains/game/test/support/friendships"

# A season duel offered to a friend: what they see of the deck they would face, and the decks they can answer with.
class ArenaDuelChallengesTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include Decks
  include Friendships

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    Presences.open(@lea, @hugo)
    make_friends(@lea, @hugo)
    arena_editions([ 347800 ])
    @duel = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token).value!
  end

  test "the friend sees each game's name, its printed figures and rarity, and answers with a loadout" do
    cards = @duel.snapshot(:challenger).sort_by { it[:cost] }
    sign_in(@hugo)
    get duels_path(locale: :en)

    assert_response :success
    assert_select ".duel-challenge__card", 15
    assert_select ".duel-challenge__title", text: "", count: 0
    assert_select ".duel-challenge__title", text: pool_title(cards.last[:appid])
    assert_equal @duel.snapshot(:challenger).map { "ATK #{it[:attack]} · DEF #{it[:defence]}" }.sort, css_select(".duel-challenge__stats").map(&:text).sort
    assert_equal cards.pluck(:rarity).sort, css_select(".duel-challenge__thumb").map { it["data-rarity"] }.sort
    assert_select "input[name=deck_token][value='#{loadout_token("conquest")}']"
  end

  test "the sender's waiting sheet names the loadout they sent" do
    sign_in(@lea)
    get duel_challenge_path(token: @duel.token, locale: :en)

    assert_select ".duel-sent__deck", "Assault"
  end
end
