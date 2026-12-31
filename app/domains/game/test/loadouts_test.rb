require "test_helper"
require "support/decks"
require "support/presences"

# The three decks every player can duel with before they own the games of a deck of their own.
class Game::LoadoutsTest < ActiveSupport::TestCase
  include Decks

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
  end

  def frozen(player = @lea, **) = Game::FrozenArenaDeck.for(player, **)

  test "each loadout holds fifteen games of the pool without a Legendary nor only basic cards, and the three cover every family" do
    pool = Game::DuelRules.arena::Pool
    decks = Game::Loadouts::ALL.map { |loadout| loadout.appids.map { pool.of(it) } }

    decks.each do |deck|
      assert_equal 15, deck.compact.uniq.size
      assert_not_includes deck.map(&:rarity), :legendary
      assert_operator deck.count { %i[common uncommon].include?(it.rarity) }, :<, 15
      assert_equal 2, deck.map(&:family).uniq.size
    end
    assert_equal Game::DuelRules.arena::FAMILIES.sort, decks.flatten.map(&:family).uniq.sort
  end

  test "a player who owns nothing plays the first loadout, or the one they pick" do
    assert_equal "loadout-assault", frozen.value!.deck_token

    picked = frozen(deck_token: "loadout-shelter").value!
    assert_equal [ "loadout-shelter", Game::Loadouts::ALL.last.appids ], [ picked.deck_token, picked.cards.pluck("appid") ]
  end

  test "a complete deck of their own comes before the loadouts, and an unknown or incomplete one that was picked is refused" do
    mine = arena_deck_of(@lea)
    short = Game::SaveArenaDeck.new.call(player: @lea, name: "Short", card_ids: mine.card_ids.first(3)).value!

    assert_equal mine.token, frozen.value!.deck_token
    [ short.token, "loadout-unknown" ].each { assert_equal Dry::Monads::Failure(:deck_incomplete), frozen(deck_token: it) }
  end

  test "the bot meets a loadout with another one, and a deck of the player's own with its best cards" do
    loadout = Game::Loadouts.default
    met = Array.new(12) { Game::BotArenaDeck.against(loadout.token, random: Random.new(it)).pluck("appid") }.uniq

    assert_equal (Game::Loadouts::ALL - [ loadout ]).map(&:appids).sort, met.sort
    assert_equal Game::BotArenaDeck.build(random: Random.new(3)), Game::BotArenaDeck.against("own-deck", random: Random.new(3))
  end

  test "two friends who own no game of the pool duel each other with loadouts" do
    Presences.open(@lea, @hugo)
    Game::Friendship.create!(low_player_id: [ @lea.id, @hugo.id ].min, high_player_id: [ @lea.id, @hugo.id ].max)
    challenge = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, deck_token: "loadout-conquest").value!
    duel = Game::AcceptChallenge.new.call(player: @hugo, token: challenge.token, move_number: challenge.move_number).value!

    assert_equal [ "active", 15, 15 ], [ duel.state, duel.snapshot(:challenger).size, duel.snapshot(:opponent).size ]
    assert_equal %w[loadout-assault loadout-conquest], duel.seats.map(&:deck_token).sort
  end
end
