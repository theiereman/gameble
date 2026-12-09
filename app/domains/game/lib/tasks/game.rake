namespace :game do
  desc "For every player: alpha decks deleted, their reservations released, the three game decks created once with their eight cards; it deletes every deck with no recipe and creates game decks only for a player left with no deck: run it once at deploy"
  task replace_alpha_decks: :environment do
    skipped = []
    failed = []
    Accounts::Player.where(deleted_at: nil).order(:id).find_each do |player|
      result = Game::ReplaceAlphaDecks.new.call(player:)
      result.success? ? skipped.concat(result.value!) : failed << player.id
    end
    skipped.each { puts "game:replace_alpha_decks: player #{it.player_id}, card season #{it.card_season_id}: reserved was already 0, left as is" }
    abort "game:replace_alpha_decks: could not replace the decks of player(s) #{failed.join(", ")}; fix them and rerun" if failed.any?

    puts "game:replace_alpha_decks: done, #{skipped.size} holding(s) skipped"
  end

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

  desc "Runs Game::RecordPastAvatarChoicesJob now: every avatar choice already published gets its row, player by player; idempotent"
  task backfill_avatar_choices: :environment do
    Game::RecordPastAvatarChoicesJob.perform_now

    puts "game:backfill_avatar_choices: done; any failure went to the error tracker, and a rerun records only what is missing"
  end

  desc "Ends every open version-1 duel with no result and no capsule: a challenge lapses, a duel under way is cancelled; idempotent"
  task end_version_one_duels: :environment do
    open = Game::Duel.where(rules_version: Game::DuelRules::VERSION, state: %w[challenged active]).pluck(:token)
    failed = open.reject { Game::EndVersionOneDuel.new.call(token: it).success? }
    abort "game:end_version_one_duels: could not end #{failed.join(", ")}; fix them and rerun" if failed.any?

    puts "game:end_version_one_duels: #{open.size} open version-1 duel(s) ended"
  end
end
