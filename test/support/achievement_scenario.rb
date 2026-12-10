require_relative "../../app/domains/game/test/support/achievement_records"
require_relative "game_packs"
require_relative "../../app/domains/game/test/support/daily_bonuses"

module AchievementScenario
  extend ActiveSupport::Concern

  include AchievementRecords
  include GamePacks
  include DailyBonuses

  included do
    setup do
      @player = accounts_players(:player)
      @other = accounts_players(:moderator)
      @common, @uncommon, @rare, @epic, @legendary = fixture_tier_ids
    end
  end

  def unlock_events(player = @player) = game_events(player, Game::AchievementUnlocked)
  def commons(kind = :regular) = pack_of(@common, kind:)

  def open_with_jobs(cards, player: @player)
    create_pack(player, cards:)
    perform_enqueued_jobs { Game::OpenPack.new.call(player:).value! }
  end

  def claim_days(days, player: @player)
    days.each do |day|
      pack = create_pack(player, kind: :bonus)
      record_daily_bonus_claim(player, day:, pack:)
    end
  end

  def reveal_modes(modes, player: @player, from: Time.utc(2026, 1, 1))
    modes.each_with_index do |mode, index|
      create_pack(player, cards: commons, opened_at: from + index.minutes).update_columns(reveal_mode: mode)
    end
  end
end
