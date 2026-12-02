require "test_helper"
require_relative "../support/shooting_duels"

# A shot commits, a job renders each human seat's board in each locale, and the bot's seat gets nothing.
class DuelStreamJobTest < ActiveJob::TestCase
  include ShootingDuels

  setup do
    @lea = accounts_players(:player)
    shooting_deck(@lea)
    @duel = rig(start_practice(@lea), challenger: Array.new(8) { [ 5, 3 ] }, opponent: Array.new(8) { [ 5, 3 ] })
  end

  def broadcasts_to(seat, locale) = ActionCable.server.pubsub.broadcasts(DuelStream.name(seat_of(@duel, seat).stream_key, locale))

  test "a shot enqueues one render of the duel once it commits" do
    assert_enqueued_with(job: DuelStreamJob, args: [ @duel.id ]) { shoot(@lea, @duel, card: 0, target: 0) }
  end

  test "the job replaces the board of the human seat in both locales with the move number, and leaves the bot's seat alone" do
    shoot(@lea, @duel, card: 0, target: 0)

    DuelStreamJob.perform_now(@duel.id)

    %i[en fr].each do |locale|
      message = broadcasts_to(:challenger, locale).sole
      assert_includes message, "action=\\\"replace\\\" target=\\\"duel-board\\\""
      assert_includes message, "data-duel-move-number-value=\\\"1\\\""
    end
    assert_empty broadcasts_to(:opponent, :en)
  end

  test "the job skips a duel that is not a started shooting duel" do
    old = Game::Duel.create!(state: "challenged")

    assert_nothing_raised { DuelStreamJob.perform_now(old.id) }
    assert_nothing_raised { DuelStreamJob.perform_now(0) }
  end
end
