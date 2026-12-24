require "test_helper"
require "support/live_duels"

# The one entry to a rules version, the version a duel keeps, and the operations that refuse a duel of another version.
class Game::DuelRulesEntryTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LiveDuels

  OTHER_VERSION = 5

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    deck_of(@lea, values: Array.new(8) { [ 5, 3 ] })
    deck_of(@hugo, values: Array.new(8) { [ 5, 3 ] })
    befriend_online(@lea, @hugo)
  end

  def with_current(version)
    singleton = Game::DuelRules.singleton_class
    singleton.alias_method :unstubbed_current, :current
    singleton.define_method(:current) { version }
    yield
  ensure
    singleton.alias_method :current, :unstubbed_current
    singleton.remove_method :unstubbed_current
  end

  def challenge = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token).value!

  def active_live_duel
    duel = challenge
    Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).value!
  end

  test "a version resolves to its rules and its kind" do
    assert_equal [ Game::DuelRules, Game::DuelRules::V2, Game::DuelRules::V3, Game::DuelRules::V4 ], [ 1, 2, 3, 4 ].map { Game::DuelRules.for(it) }
    assert_equal %i[rounds shooting lanes arena], [ 1, 2, 3, 4 ].map { Game::DuelRules.for(it)::KIND }
    assert_equal Game::DuelRules.for(2), Game::DuelRules.of_kind(:shooting)
    assert_equal [ 3, 4 ], Game::DuelRules.turn_versions
    assert_raises(KeyError) { Game::DuelRules.for(5) }
  end

  test "a duel reads its kind from its version" do
    assert_equal %i[rounds shooting lanes arena], [ 1, 2, 3, 4 ].map { Game::Duel.new(rules_version: it).kind }
  end

  test "a challenge and a practice take the current version and keep it" do
    duel = challenge
    practice = start_practice(@lea)

    assert_equal [ Game::DuelRules.current ] * 2, [ duel.rules_version, practice.rules_version ]
    with_current(OTHER_VERSION) { assert_equal Game::DuelRules.for(3)::VERSION, Game::Duel.find(duel.id).rules_version }
  end

  test "new duels are to start under the season rules, with decks of fifteen cards" do
    rules = Game::DuelRules.for(Game::DuelRules::CURRENT_VERSION)

    assert_equal :arena, rules::KIND
    assert_equal 15, rules::DECK_SIZE
  end

  test "every operation that plays an active duel refuses a duel of another version than the current one" do
    duel = active_live_duel

    with_current(OTHER_VERSION) do
      assert_equal [ :superseded ] * 4, [
        Game::PlaceCards.new.call(player: @lea, token: duel.token, turn: duel.awaited_turn, cards: []),
        Game::RevealOverdueTurn.new.call(token: duel.token, turn: duel.awaited_turn),
        Game::ForfeitByAbsence.new.call(token: duel.token, turn: duel.awaited_turn),
        Game::RemindDuelTurn.new.call(token: duel.token, turn: duel.awaited_turn)
      ].map(&:failure)
    end
  end

  test "accepting a challenge of another version than the current one is refused" do
    duel = challenge

    with_current(OTHER_VERSION) do
      assert_equal :superseded, Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).failure
    end
  end

  test "a bot placement in a duel of another version is refused" do
    practice = start_practice(@lea)

    with_current(OTHER_VERSION) do
      assert_equal :superseded, Game::PlaceBotCards.new.call(token: practice.token, turn: practice.awaited_turn).failure
    end
  end

  test "a removal still ends an open duel of the other version" do
    duel = active_live_duel

    with_current(OTHER_VERSION) { assert Game::ReleasePlayer.new.call(player: @lea).success? }

    assert_equal [ "finished", "removed" ], duel.reload.then { [ it.state, it.ending ] }
  end

  test "ending the challenges of a player and of a trade still ends a challenge of the other version" do
    duel = challenge

    with_current(OTHER_VERSION) { assert Game::EndChallengesOf.new.call(player: @lea).success? }

    assert_equal "lapsed", duel.reload.state
  end

  test "no file outside the rules names a rules version's class" do
    allowed = %r{app/domains/game/(?:app/models/game|test)/duel_rules}
    offenders = Dir.glob(Rails.root.join("{app,lib,config,test,script}/**/*.{rb,erb,rake,ts,js}")).filter_map do |path|
      relative = Pathname(path).relative_path_from(Rails.root).to_s
      relative if !relative.match?(allowed) && File.read(path).match?(/DuelRules::V\d/)
    end

    assert_empty offenders
  end
end
