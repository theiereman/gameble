require "test_helper"

class Game::MilestoneBackNoticesTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @player = accounts_players(:player)
    @other = accounts_players(:moderator)
  end

  {
    "luck_is_a_marketing_concept" => "trefle-fane", "leave_request_denied" => "assidu",
    "market_concentration" => "siege-social", "a_strictly_professional_relationship" => "contrat",
    "abuse_of_dominant_position" => "duelliste"
  }.each do |achievement, back|
    test "the achievement #{achievement} names #{back} in the catalogue and tells its player in play, not from the backfill" do
      assert_equal [ :achievement, achievement ], Game::CardBackCatalog.find(back).unlock.to_h.values_at(:kind, :target)
      assert_equal back, Game::CardBackCatalog.for_achievement(achievement).key

      assert_enqueued_with(job: PlayerStreamJob, args: [ [ { player_id: @player.id, card_back: back } ] ]) do
        Game::UnlockCardBack.new.call(player: @player, back:).value!
      end
      assert_no_enqueued_jobs(only: PlayerStreamJob) do
        Game::UnlockCardBack.new.call(player: @other, back:, retroactive: true).value!
      end
    end
  end
end
