require "test_helper"
require_relative "../support/catalog_seeds"
require_relative "../support/rake_tasks"

# catalog:duel_values: fills the duel values of the published cards that have none, once.
class CatalogDuelValuesTaskTest < ActiveSupport::TestCase
  include CatalogSeeds
  include RakeTasks

  setup { rake_task("catalog:duel_values") }

  def run_task
    rake_task("catalog:duel_values").execute
  end

  test "fills the cards of a published season that have no values and leaves the filled ones as they are" do
    season = seed_card_seasons(distinct_scores(21))
    assert Catalog::PublishSeason.new.call(number: season.number, name_en: "Spring", name_fr: "Printemps").success?
    cards = Catalog::CardSeason.where(season_id: season.id)
    filled = cards.order(:id).pluck(:id, :duel_attack, :duel_defence)
    cards.update_all(duel_attack: nil, duel_defence: nil)
    cards.order(:id).first.update_columns(duel_attack: 7, duel_defence: 3)

    capture_io { run_task }

    refreshed = cards.order(:id).pluck(:id, :duel_attack, :duel_defence)
    assert_equal [ filled.first.first, 7, 3 ], refreshed.first
    assert_equal filled.drop(1), refreshed.drop(1)
    assert_equal refreshed, capture_io { run_task }.then { cards.order(:id).pluck(:id, :duel_attack, :duel_defence) }
  end
end
