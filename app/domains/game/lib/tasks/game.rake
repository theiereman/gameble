namespace :game do
  desc "Runs Game::HealBanksJob now: ten packs for players who never had one, short banks topped up to ten, all packs available at once, unopened packs of an earlier season redrawn in the published one; idempotent"
  task top_up_banks: :environment do
    abort "game:top_up_banks heals development data only" if Rails.env.production?

    Game::HealBanksJob.perform_now
  end

  desc "Runs Game::BackfillPlayerStatesJob now: a game_player_states row for every player without one, banned included; idempotent"
  task backfill_player_states: :environment do
    Game::BackfillPlayerStatesJob.perform_now
    missing = Game::BackfillPlayerStatesJob.players_without_a_row
    if missing.positive?
      abort "game:backfill_player_states: #{missing} player(s) still without a game_player_states row " \
        "(failures reported to the error tracker); fix them and rerun"
    end

    puts "game:backfill_player_states: every player has their game_player_states row"
  end

  desc "Runs Game::BackfillFriendCodesJob now: a friend code for every player without one, banned included; idempotent"
  task backfill_friend_codes: :environment do
    Game::BackfillFriendCodesJob.perform_now
    missing = Game::BackfillFriendCodesJob.players_without_a_code
    abort "game:backfill_friend_codes: #{missing} player(s) still without a friend code; fix them and rerun" if missing.positive?

    puts "game:backfill_friend_codes: every player has their friend code"
  end

  desc "Runs Game::BackfillFortunesJob now: every player's luck tallies rebuilt from their opened packs, banned included; idempotent"
  task backfill_fortunes: :environment do
    Game::BackfillFortunesJob.perform_now
    behind = Game::BackfillFortunesJob.players_out_of_tally
    abort "game:backfill_fortunes: #{behind} player(s) whose tally misses packs (failures reported to the error tracker); rerun" if behind.positive?

    puts "game:backfill_fortunes: every opened pack is in its player's tallies"
  end

  desc "Runs Game::BackfillAchievementsJob now: every achievement a player in good standing already met is granted, without a toast; idempotent"
  task backfill_achievements: :environment do
    Game::BackfillAchievementsJob.perform_now

    puts "game:backfill_achievements: done; any failure went to the error tracker, and a rerun grants only what is missing"
  end

  desc "Runs Game::ComputeDuelStatsJob now when no card has a duel profile yet; idempotent"
  task compute_first_duel_stats: :environment do
    if Game::DuelStat.none?
      Game::ComputeDuelStatsJob.perform_now("first")
      puts "game:compute_first_duel_stats: #{Game::DuelStat.count} duel profile(s) computed"
    else
      puts "game:compute_first_duel_stats: the duel profiles already exist; the weekly run keeps them current"
    end
  end

  desc "Runs Game::GradeMembersJob now when the reorganisation of services is not yet announced: grades every member without announcing any promotion, then announces the reorganisation; idempotent"
  task grade_members_first_run: :environment do
    if Game::FeedEntry.reorganised?
      puts "game:grade_members_first_run: the reorganisation is already announced; the nightly run grades the members"
    elsif Game::GradeMembersJob.perform_now == :below_cohort
      puts "game:grade_members_first_run: fewer than #{Game::Services::MINIMUM_COHORT} active members; the nightly run grades them once the cohort is reached"
    elsif Game::FeedEntry.reorganised?
      puts "game:grade_members_first_run: #{Game::ServiceGrade.distinct.count(:player_id)} member(s) hold a grade, the reorganisation announced"
    else
      abort "game:grade_members_first_run: grading did not complete for every member (failures reported to the error tracker); fix them and rerun"
    end
  end

  desc "Runs Game::BackfillWeeklyPioneers now: the first of the pioneer ranking named for every past week still unnamed, granting the achievement; idempotent, and a failure is reported without stopping the boot"
  task backfill_weekly_pioneers: :environment do
    named = Game::BackfillWeeklyPioneers.new.call.value!
    puts "game:backfill_weekly_pioneers: #{named} week(s) named"
  rescue StandardError => error
    Rails.error.report(error)
    puts "game:backfill_weekly_pioneers: failed (reported to the error tracker); the next boot names the weeks still missing"
  end

  desc "Creates the first, closed market settings version if there is none; idempotent"
  task create_first_market_settings: :environment do
    Game::Market::CreateFirstSettings.new.call.value!

    puts "game:create_first_market_settings: the market has its settings"
  end

  desc "Runs Game::BackfillCardBacksJob now: the back of every set whose back tier a player in good standing already reached is unlocked, without a toast; idempotent"
  task backfill_card_backs: :environment do
    Game::BackfillCardBacksJob.perform_now

    puts "game:backfill_card_backs: done; any failure went to the error tracker, and a rerun unlocks only what is missing"
  end

  desc "Runs Game::DropFriendsAndTradesJob now: deleted or banned players' open trades cancelled, their friendships and invitations dropped; idempotent"
  task drop_friends_and_trades: :environment do
    Game::DropFriendsAndTradesJob.perform_now
    left = Game::DropFriendsAndTradesJob.players_with_ties.count
    if left.positive?
      abort "game:drop_friends_and_trades: #{left} deleted or banned player(s) still have friends, invitations or open trades " \
        "(failures reported to the error tracker); fix them and rerun"
    end

    puts "game:drop_friends_and_trades: no deleted or banned player has friends, invitations or open trades left"
  end

  desc "Runs Game::BackfillExchangesTabs now: the friends tab kept for players with an accepted friend trade closed in the last 30 days and no stored tab; idempotent"
  task backfill_exchanges_tabs: :environment do
    players = Game::BackfillExchangesTabs.new.call.value!

    puts "game:backfill_exchanges_tabs: #{players} player(s) now open the exchanges on the friends tab"
  end
end
