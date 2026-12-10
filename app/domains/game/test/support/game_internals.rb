require "support/singleton_stub"

# The game's jobs and handlers, run, observed or replaced by tests outside the game.
module GameInternals
  include SingletonStub

  def with_set_tier_record(replacement, &) = stub_singleton(Game::SetTier, :record, replacement, &)
  def with_achievement_grants(replacement, &) = stub_singleton(Game::GrantAchievementsJob, :perform_later, replacement, &)
  def performing_achievement_grants(&) = perform_enqueued_jobs(only: Game::GrantAchievementsJob, &)
  def card_back_job_args = enqueued_jobs.select { it[:job] == Game::GrantCardBacksJob }.map { it[:args] }
  def achievement_job_args = enqueued_jobs.select { it[:job] == Game::GrantAchievementsJob }.map { it[:args] }
  def backfill_achievements! = Game::BackfillAchievementsJob.perform_now
  def handle_achievements(event) = Game::Handlers::Achievements.call(event)
  def handle_removal_follow_ups(event) = Game::Handlers::RemovalFollowUps.call(event)
  def grant_achievements!(player) = Game::GrantAchievementsJob.perform_now(player.id)
  def heal_banks_queue = Game::HealBanksJob.new.queue_name
  def players_without_a_friend_code = Game::BackfillFriendCodesJob.players_without_a_code
  def players_without_a_state_row = Game::BackfillPlayerStatesJob.players_without_a_row

  # [ job name, whether it enqueues after commit ]
  def game_job_commit_settings
    [ Game::HealBanksJob, Game::BackfillPlayerStatesJob ].map { [ it.name, it.enqueue_after_transaction_commit ] }
  end
end
