require_relative "../../app/domains/game/test/support/achievement_records"
require_relative "game_packs"
require_relative "holdings"
require_relative "rake_tasks"

module BackfillScenario
  extend ActiveSupport::Concern

  include AchievementRecords
  include GamePacks
  include Holdings
  include RakeTasks

  included do
    setup do
      rake_task("game:backfill_achievements")
      @player = accounts_players(:player)
      @other = accounts_players(:moderator)
      @banned = accounts_players(:banned)
      [ @player, @other, @banned ].each { create_pack(it, cards: pack_of(fixture_tier_ids.first), opened_at: Time.current) }
      create_pack(@player, cards: [ fixture_tier_ids.last ] * 5, opened_at: Time.current)
      hold(@player, fixture_tier_ids.last, 5)
    end
  end

  def expected
    (%w[first_booster first_legendary statistical_non_compliance packaging_irregularity excellence_in_mediocrity diversified_portfolio].map { [ @player.id, it ] } +
      %w[first_booster packaging_irregularity excellence_in_mediocrity].map { [ @other.id, it ] }).sort
  end
end
