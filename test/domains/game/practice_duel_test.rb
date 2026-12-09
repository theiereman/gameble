require "test_helper"
require_relative "../../support/shooting_duels"

# A practice duel against the bot: how it starts, how a shot and a pass are written, how it ends, and what it never feeds.
class Game::PracticeDuelTest < ActiveSupport::TestCase
  include ShootingDuels
  include ActiveJob::TestHelper

  setup do
    @lea = accounts_players(:player)
    shooting_deck(@lea)
  end

  def events(type) = Rails.configuration.event_store.read.of_type([ type ]).count

  def human_first
    duel = start_practice(@lea)
    rig(duel, challenger: Array.new(8) { [ 5, 3 ] }, opponent: Array.new(8) { [ 5, 3 ] })
  end

  test "a practice duel opens against a private bot with both decks frozen at eight cards" do
    duel = start_practice(@lea)

    assert_equal [ "active", "practice", 2, 8, 8 ], [ duel.state, duel.mode, duel.rules_version, duel.snapshot(:challenger).size, duel.snapshot(:opponent).size ]
    assert_includes %w[challenger opponent], duel.first_caller
    assert_equal [ [ 22, 21 ], [ 21, 22 ] ].fetch(duel.first_caller == "challenger" ? 0 : 1), [ duel.challenger_life, duel.opponent_life ]
    bot = Accounts::PlayerById.call(seat_of(duel, :opponent).player_id)
    assert_predicate bot, :bot?
    assert_equal @lea.id, bot.bot_of_id
    assert_equal "private", bot.visibility
    assert_equal 1, events(Game::PracticeDuelStarted)
    assert_operator duel.snapshot(:opponent).sum { it[:attack] + it[:defence] }, :<=, Game::DuelRules.shooting::BUDGET
    assert_equal duel.snapshot(:opponent).map { it[:defence] }, duel.snapshot(:opponent).map { it[:defence] }.sort.reverse
  end

  test "a second start returns the practice duel in progress and one bot serves every practice" do
    first = start_practice(@lea)

    assert_equal first, start_practice(@lea)
    assert_equal 1, Accounts::Player.where(bot_of_id: @lea.id).count
  end

  test "a player with no usable deck gets deck_incomplete" do
    result = Game::StartPracticeDuel.new.call(player: accounts_players(:moderator))

    assert_equal Dry::Monads::Failure(:deck_incomplete), result
  end

  test "the bot's first shot is queued when it shoots first" do
    duel = nil
    assert_enqueued_with(job: Game::DuelBotJob, queue: "duel_bots") { duel = Game::StartPracticeDuel.new.call(player: @lea, first: :opponent).value! }

    assert_equal [ "opponent", "opponent" ], [ duel.first_caller, duel.shooter ]
    assert_not_nil duel.move_deadline_at
  end

  test "a human shot is written with the roll the server drew, hands the turn to the bot and queues its answer" do
    duel = human_first

    assert_enqueued_with(job: Game::DuelBotJob, queue: "duel_bots") { assert_predicate shoot(@lea, duel, card: 0, target: 1), :success? }

    row = duel.reload.shots.sole
    assert_equal [ 1, "challenger", 0, 1, 5, 3 ], [ row.number, row.shooter, row.card_index, row.target_index, row.attack, row.defence ]
    assert_includes 0...800, row.roll
    assert_equal row.roll < 500, row.hit
    assert_equal [ 1, "opponent" ], [ duel.move_number, duel.shooter ]
    assert_equal 1, events(Game::DuelShotPlayed)
    assert_not_nil duel.move_deadline_at
  end

  test "the same shot token twice writes one shot and answers the recorded one" do
    duel = human_first

    first = shoot(@lea, duel, card: 0, target: 0, shot_token: "once")
    again = Game::Shoot.new.call(player: @lea, token: duel.token, move_number: 0, card: 0, target: 0, shot_token: "once")

    assert_equal [ true, true ], [ first.success?, again.success? ]
    assert_equal first.value!, again.value!
    assert_equal 1, duel.reload.shots.count
  end

  test "a stale move, a stranger's move, a card out of hand and a target out of the front row are refused" do
    duel = human_first

    assert_equal Dry::Monads::Failure(:not_your_move), Game::Shoot.new.call(player: @lea, token: duel.token, move_number: 3, card: 0, target: 0)
    assert_equal Dry::Monads::Failure(:card_not_in_hand), shoot(@lea, duel, card: 4, target: 0)
    assert_equal Dry::Monads::Failure(:target_not_in_front), shoot(@lea, duel, card: 0, target: 3)
    assert_equal Dry::Monads::Failure(:target_not_in_front), shoot(@lea, duel, card: 0, target: nil)
    assert_equal Dry::Monads::Failure(:duel_not_found), shoot(accounts_players(:moderator), duel, card: 0, target: 0)
    assert_empty duel.reload.shots
  end

  test "the bot answers on its move only, once, and a stale job does nothing" do
    duel = human_first
    shoot(@lea, duel, card: 0, target: 0)
    move = duel.reload.move_number

    assert_equal Dry::Monads::Failure(:not_your_move), Game::PlayBotShot.new.call(token: duel.token, move_number: move - 1)
    assert_predicate Game::PlayBotShot.new.call(token: duel.token, move_number: move), :success?
    assert_equal Dry::Monads::Failure(:not_your_move), Game::PlayBotShot.new.call(token: duel.token, move_number: move)

    duel.reload
    assert_equal [ 2, "challenger", "opponent" ], [ duel.shots.count, duel.shooter, duel.shots.last.shooter ]
  end

  test "a pass hands the turn on and the third pass loses by absence" do
    duel = human_first
    3.times do
      assert_predicate Game::PassTurn.new.call(player: @lea, token: duel.token, move_number: duel.reload.move_number), :success?
      Game::PlayBotShot.new.call(token: duel.token, move_number: duel.reload.move_number) if duel.reload.state == "active"
    end

    duel.reload
    assert_equal [ "finished", "absence", "opponent" ], [ duel.state, duel.ending, duel.result ]
    assert_equal [ "left", "left" ], duel.seats.map(&:status)
    assert_equal 1, events(Game::DuelFinished)
  end

  test "a duel ended by a K.-O. is finished with its lives kept at zero, never enters the record, history, achievements or the bell, and frees the seat" do
    duel = start_practice(@lea)
    rig(duel, challenger: Array.new(8) { [ 10, 1 ] }, opponent: Array.new(8) { [ 1, 0 ] })
    shoot_until_over(duel)

    duel.reload
    assert_equal [ "finished", "challenger", 0 ], [ duel.state, duel.result, duel.opponent_life ]
    assert_includes %w[ko own_riposte_ko], duel.ending
    assert_equal 0, duel.shots.order(:id).last.opponent_life_after
    assert_equal [ "left", "left" ], duel.seats.map(&:status)
    assert_equal 1, events(Game::DuelFinished)
    assert_equal Game::DuelRecord::NONE, Game::DuelRecord.call(@lea)
    assert_empty Game::RecentDuels.call(@lea)
    assert_empty Game::BellItems.call(@lea).duels
    assert_equal 0, Game::DuelAchievementMetrics::SQL.fetch(:duels_finished).then { Game::Duel.connection.select_value(Game::Duel.sanitize_sql_array([ it, { player_id: @lea.id } ])) }
    assert_nil Game::DuelInProgress.call(@lea)
    assert_predicate start_practice(@lea), :persisted?
    assert_equal 2, Game::Duel.practice.count
  end

  def shoot_until_over(duel)
    20.times do
      duel.reload
      break if duel.state == "finished"

      move = duel.move_number
      state = duel.engine_state
      if state.shooter == :challenger
        shoot(@lea, duel, card: state.hand(:challenger).first, target: state.front_row(:opponent).first)
      else
        Game::PlayBotShot.new.call(token: duel.token, move_number: move)
      end
    end
  end

  test "the sweep replays a lost bot job and leaves the human's turn alone" do
    duel = human_first
    shoot(@lea, duel, card: 0, target: 0)

    travel_to 10.seconds.from_now do
      assert_includes Game::DuelsDue.call(Time.current), duel.token
      assert_enqueued_with(job: Game::DuelBotJob, args: [ duel.token, duel.reload.move_number ]) { Game::SweepDuelDeadlinesJob.perform_now }
    end
    Game::PlayBotShot.new.call(token: duel.token, move_number: duel.reload.move_number)
    travel_to 10.seconds.from_now do
      assert_not_includes Game::DuelsDue.call(Time.current), duel.token
    end
  end
end
