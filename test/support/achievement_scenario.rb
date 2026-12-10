module AchievementScenario
  extend ActiveSupport::Concern

  included do
    setup do
      @player = accounts_players(:player)
      @other = accounts_players(:moderator)
      @common, @uncommon, @rare, @epic, @legendary = fixture_tier_ids
    end
  end

  def unlocked(player = @player) = Game::AchievementUnlock.where(player_id: player.id).order(:id).pluck(:achievement)
  def unlock_events(player = @player) = game_events(player, Game::AchievementUnlocked)
  def commons(kind = :regular) = Array.new(kind.to_s == "bonus" ? Game::Pack::BONUS_SIZE : Game::Pack::SIZE, @common)

  def open_with_jobs(cards, player: @player)
    create_pack(player, cards:)
    perform_enqueued_jobs { Game::OpenPack.new.call(player:).value! }
  end

  def claim_days(days, player: @player)
    days.each do |day|
      pack = create_pack(player, kind: :bonus)
      Game::DailyBonusClaim.create!(player_id: player.id, day:, pack_id: pack.id)
    end
  end

  def reveal_modes(modes, player: @player, from: Time.utc(2026, 1, 1))
    modes.each_with_index do |mode, index|
      create_pack(player, cards: commons, opened_at: from + index.minutes).update_columns(reveal_mode: mode)
    end
  end
end
