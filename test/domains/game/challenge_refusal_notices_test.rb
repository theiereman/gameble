require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../support/shooting_duels"
require_relative "../../support/challenge_scenario"

class Game::ChallengeRefusalNoticesTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LiveDuels
  include ShootingDuels
  include ChallengeScenario

  test "a refusal notifies the friend's stream only" do
    duel = challenge
    answer(Game::RefuseChallenge, duel).value!

    notices = PlayerStream.notices(Rails.configuration.event_store.read.of_type([ Game::DuelChallengeRefused ]).last)

    assert_equal [ [ @hugo.id, "refused", "opponent" ] ], notices.map { [ it[:player_id], it[:kind], it[:role] ] }
  end
end
