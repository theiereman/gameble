require "test_helper"
require_relative "../../../../test/support/catalog_seeds"
require_relative "../../../../test/support/singleton_stub"

# Game::DraftSeasonAnnouncementJob: a published season asks for an announcement draft once the publication commits.
class Game::DraftSeasonAnnouncementJobTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include CatalogSeeds
  include SingletonStub

  Drafting = Struct.new(:result, :asked) do
    def call(facts:)
      asked << facts
      result
    end
  end

  def publish_season
    season = seed_card_seasons(distinct_scores(150))
    Catalog::PublishSeason.new.call(number: season.number, name_en: "Spring", name_fr: "Printemps").value!
  end

  def drafting(result)
    operation = Drafting.new(result, [])
    stub_singleton(Accounts::DraftExceptionalCommunication, :new, -> { operation }) { yield operation }
  end

  test "publishing a season enqueues the draft once the publication commits" do
    assert_enqueued_with(job: Game::DraftSeasonAnnouncementJob) { publish_season }
  end

  test "a failed publication enqueues no draft" do
    assert_no_enqueued_jobs(only: Game::DraftSeasonAnnouncementJob) do
      Catalog::PublishSeason.new.call(number: 99, name_en: "Spring", name_fr: "Printemps")
    end
  end

  test "the facts hold a season number and a card count and nothing about a player" do
    season = publish_season

    drafting(Dry::Monads::Success(nil)) do |operation|
      Game::DraftSeasonAnnouncementJob.perform_now(season.id)

      cards = Catalog::CardSeasonFacts.call.where(season_id: season.id).size
      assert_equal [ { event: "season_published", season_number: season.number, cards: } ], operation.asked
    end
  end

  test "an unavailable draft ends the job quietly" do
    season = publish_season

    drafting(Dry::Monads::Failure(:draft_unavailable)) do
      assert_nothing_raised { Game::DraftSeasonAnnouncementJob.perform_now(season.id) }
    end
  end
end
