require "test_helper"
require_relative "../support/live_duels"
require_relative "../../app/domains/game/test/support/shooting_duels"

# A job renders each human seat's board in each locale; the bot's seat gets nothing.
class DuelStreamJobTest < ActiveJob::TestCase
  include LiveDuels
  include ShootingDuels

  setup do
    @lea = accounts_players(:player)
    deck_of(@lea)
    @duel = start_practice(@lea)
  end

  def broadcasts_to(seat, locale) = ActionCable.server.pubsub.broadcasts(DuelStream.name(seat_of(@duel, seat).stream_key, locale))

  test "the job replaces the board of the human seat in both locales, and leaves the bot's seat alone" do
    DuelStreamJob.perform_now(@duel.id)

    %i[en fr].each do |locale|
      assert_includes broadcasts_to(:challenger, locale).sole, "action=\\\"replace\\\" target=\\\"duel-board\\\""
    end
    assert_empty broadcasts_to(:opponent, :en)
  end

  test "the job skips a duel that is not a started duel on the lanes board" do
    old = Game::Duel.create!(state: "challenged")

    assert_nothing_raised { DuelStreamJob.perform_now(old.id) }
    assert_nothing_raised { DuelStreamJob.perform_now(0) }
  end
end
