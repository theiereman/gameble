module BackfillScenario
  extend ActiveSupport::Concern

  included do
    setup do
      rake_task("game:backfill_achievements")
      @player = accounts_players(:player)
      @other = accounts_players(:moderator)
      @banned = accounts_players(:banned)
      [ @player, @other, @banned ].each { create_pack(it, cards: [ fixture_tier_ids.first ] * Game::Pack::SIZE, opened_at: Time.current) }
      create_pack(@player, cards: [ fixture_tier_ids.last ] * 5, opened_at: Time.current)
      Game::Holding.create!(player_id: @player.id, card_season_id: fixture_tier_ids.last, quantity: 5)
    end
  end

  def unlocked = Game::AchievementUnlock.pluck(:player_id, :achievement).sort

  def expected
    (%w[first_booster first_legendary statistical_non_compliance packaging_irregularity excellence_in_mediocrity diversified_portfolio].map { [ @player.id, it ] } +
      %w[first_booster packaging_irregularity excellence_in_mediocrity].map { [ @other.id, it ] }).sort
  end
end
