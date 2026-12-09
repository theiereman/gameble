require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../support/shooting_duels"

# The one entry to a rules version, the version a duel keeps, and the operations that refuse a duel of another version.
class Game::DuelRulesEntryTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LiveDuels
  include ShootingDuels

  OTHER_VERSION = 3

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    shooting_deck(@lea)
    shooting_deck(@hugo)
    befriend(@lea, @hugo)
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
    assert_equal [ Game::DuelRules, Game::DuelRules::V2, Game::DuelRules::V3 ], [ 1, 2, 3 ].map { Game::DuelRules.for(it) }
    assert_equal %i[rounds shooting lanes], [ 1, 2, 3 ].map { Game::DuelRules.for(it)::KIND }
    assert_equal Game::DuelRules.for(2), Game::DuelRules.of_kind(:shooting)
    assert_raises(KeyError) { Game::DuelRules.for(4) }
  end

  test "a duel reads its kind from its version" do
    assert_equal %i[rounds shooting lanes], [ 1, 2, 3 ].map { Game::Duel.new(rules_version: it).kind }
  end

  test "a challenge and a practice take the current version and keep it" do
    duel = challenge
    practice = start_practice(@lea)

    assert_equal [ Game::DuelRules.current ] * 2, [ duel.rules_version, practice.rules_version ]
    with_current(OTHER_VERSION) { assert_equal Game::DuelRules.for(2)::VERSION, Game::Duel.find(duel.id).rules_version }
  end

  test "while the lanes rules are current no duel starts and no duel row is written" do
    challenged = challenge

    with_current(OTHER_VERSION) do
      assert_no_difference -> { Game::Duel.count + Game::DuelSeat.count } do
        results = [
          Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token),
          Game::ChallengeFromTrade.new.call(player: @lea, trade_id: 0, days: 1),
          Game::StartPracticeDuel.new.call(player: @lea),
          Game::AcceptChallenge.new.call(player: @hugo, token: challenged.token, move_number: challenged.move_number)
        ]
        assert_equal [ :duel_start_unavailable, :duel_start_unavailable, :duel_start_unavailable, :superseded ], results.map(&:failure)
      end
    end
  end

  test "new duels are to start under the lanes rules, which price a card and a deck" do
    rules = Game::DuelRules.for(Game::DuelRules::CURRENT_VERSION)

    assert_equal :lanes, rules::KIND
    assert_equal [ 85, 6 ], [ rules.deck_budget, rules.cost(2, 3) ]
  end

  test "every operation that plays an active duel refuses a duel of another version than the current one" do
    duel = active_live_duel

    with_current(OTHER_VERSION) do
      assert_equal [ :superseded ] * 5, [
        Game::PassTurn.new.call(player: @lea, token: duel.token, move_number: duel.move_number),
        Game::Shoot.new.call(player: @lea, token: duel.token, move_number: duel.move_number, card: 0, target: 0),
        Game::PassOverdueTurn.new.call(token: duel.token, move_number: duel.move_number),
        Game::ForfeitByAbsence.new.call(token: duel.token, move_number: duel.move_number),
        Game::RemindDuelShot.new.call(token: duel.token, move_number: duel.move_number)
      ].map(&:failure)
    end
  end

  test "accepting a challenge of another version than the current one is refused" do
    duel = challenge

    with_current(OTHER_VERSION) do
      assert_equal :superseded, Game::AcceptChallenge.new.call(player: @hugo, token: duel.token, move_number: duel.move_number).failure
    end
  end

  test "a bot shot of a duel of another version is refused" do
    practice = Game::StartPracticeDuel.new.call(player: @lea, first: :opponent).value!

    with_current(OTHER_VERSION) do
      assert_equal :superseded, Game::PlayBotShot.new.call(token: practice.token, move_number: practice.move_number).failure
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
    allowed = %r{app/domains/game/app/models/game/duel_rules|test/domains/game/duel_rules}
    offenders = Dir.glob(Rails.root.join("{app,lib,config,test,script}/**/*.{rb,erb,rake,ts,js}")).filter_map do |path|
      relative = Pathname(path).relative_path_from(Rails.root).to_s
      relative if !relative.match?(allowed) && File.read(path).match?(/DuelRules::V\d/)
    end

    assert_empty offenders
  end
end
