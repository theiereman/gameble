require "test_helper"
require "support/live_duels"

# A practice duel against the bot: how it starts, and that one runs at a time.
class Game::PracticeDuelTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LiveDuels

  setup do
    @lea = accounts_players(:player)
    deck_of(@lea)
  end

  def events(type) = Rails.configuration.event_store.read.of_type([ type ]).count

  test "a practice duel opens against a private bot under the rules in force and queues the bot" do
    duel = nil
    assert_enqueued_with(job: Game::DuelBotJob, queue: "duel_bots") { duel = start_practice(@lea) }

    assert_equal [ "active", "practice", Game::DuelRules.current, 8, 8 ],
      [ duel.state, duel.mode, duel.rules_version, duel.snapshot(:challenger).size, duel.snapshot(:opponent).size ]
    bot = Accounts::PlayerById.call(duel.seats.find_by!(role: "opponent").player_id)
    assert_predicate bot, :bot?
    assert_equal @lea.id, bot.bot_of_id
    assert_equal "private", bot.visibility
    assert_equal 1, events(Game::PracticeDuelStarted)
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
end
