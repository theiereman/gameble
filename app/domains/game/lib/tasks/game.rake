namespace :game do
  desc "For every player: alpha decks deleted, their reservations released, the three game decks created once with their eight cards; it deletes every deck with no recipe and creates game decks only for a player left with no deck: run it once at deploy"
  task replace_alpha_decks: :environment do
    skipped = []
    failed = []
    Accounts::PlayerDirectory.call.where(deleted_at: nil).order(:id).find_each do |player|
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

  desc "Rewears every graded member's service once: the best grade, ties going to the service where the member ranks highest; idempotent"
  task rebalance_services_once: :environment do
    if Game::RebalanceServices.done?
      puts "game:rebalance_services_once: the services were already rebalanced"
    else
      worn = Game::RebalanceServices.new.call.value!
      puts "game:rebalance_services_once: #{worn.sum { it.last }} member(s) rewore their service: #{worn.map { |service, count| "#{service} #{count}" }.join(", ")}"
    end
  end

  desc "Seats a first Committee before the next season is published, from the race of the season under way, when no seat was ever awarded and someone leads a race; idempotent"
  task award_seats_first_run: :environment do
    season = Catalog::PublishedSeason.call
    now = Time.current
    if Game::ServiceSeat.exists?
      puts "game:award_seats_first_run: a Committee is already seated; the next season's publication seats the next one"
    elsif season.nil? || Game::SeatRace.call(from: season.published_at, to: now).values.all?(&:empty?)
      puts "game:award_seats_first_run: nobody leads a race yet; the next season's publication seats the Committee"
    else
      seats = Game::AwardSeats.new.call(season:, from: season.published_at, to: now).value!
      puts "game:award_seats_first_run: season #{season.number} Committee seated in #{seats.compact.keys.join(", ")}"
    end
  end

  desc "Runs Game::SnapshotStandingsJob now when standings exist and no week was snapshotted yet, so Mes indicateurs has a first week before the Monday run; idempotent"
  task snapshot_standings_first_run: :environment do
    if Game::ServiceSnapshot.exists?
      puts "game:snapshot_standings_first_run: a week is already snapshotted; the Monday run takes the next ones"
    elsif Game::ServiceStanding.none?
      puts "game:snapshot_standings_first_run: no standings yet; the first grading writes them"
    else
      week_start = Game::SnapshotStandingsJob.perform_now
      puts "game:snapshot_standings_first_run: the week of #{week_start} snapshotted"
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
  desc "Runs Game::DropFriendsAndTradesJob now: deleted or banned players' open trades cancelled, their friendships and invitations dropped; idempotent"
  task drop_friends_and_trades: :environment do
    Game::DropFriendsAndTradesJob.perform_now
    left = Game::DropFriendsAndTradesJob.players_with_ties.count
    if left.positive?
      abort "game:drop_friends_and_trades: #{left} deleted or banned player(s) still have friends, invitations, open trades or a squad " \
        "(failures reported to the error tracker); fix them and rerun"
    end

    puts "game:drop_friends_and_trades: no deleted or banned player has friends, invitations or open trades left"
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

  desc "Counts what the switch to rules version 3 will end, delete and close, writing nothing"
  task count_switch_leftovers: :environment do
    say = ->(line) { puts "game:count_switch_leftovers: #{line}" }

    ApplicationRecord.connected_to(role: :reading, prevent_writes: true) do
      duels = Game::SwitchLeftovers.open_duels
      by_kind = duels.map { "#{it.state} #{it.mode}" }.tally.sort.map { |kind, count| "#{kind} #{count}" }
      over = Game::SwitchLeftovers.over_budget

      say.("#{duels.size} open version-2 duel(s)#{": #{by_kind.join(", ")}" if by_kind.any?}; #{duels.count(&:staked)} with a stake")
      say.("#{Game::SwitchLeftovers.seum_gauges} seum gauge(s)")
      say.("#{over.total} stored deck(s) over the budget of #{Game::DeckBuilder.budget}: #{over.own} of players' own, #{over.game_made} game deck(s)")
      say.("#{Game::SwitchLeftovers.stranded_trade_tokens.size} stranded trade(s)")
    end
  end

  desc "The switch to rules version 3: version-2 duels ended, seum deleted, game decks rebuilt, stranded trades closed; idempotent"
  task switch_to_rules_version_3: :environment do
    say = ->(line) { puts "game:switch_to_rules_version_3: #{line}" }
    failed = []
    done = ->(result, what) { result.success? || !failed.push("#{what} (#{result.failure})") }

    Rake::Task["game:count_switch_leftovers"].execute

    ended = Game::SwitchLeftovers.open_duels.count { done.(Game::EndSupersededDuel.new.call(token: it.token), "duel #{it.token}") }
    say.("#{ended} open version-2 duel(s) ended")

    gauges = Game::RetireSeum.new.call.value!
    say.("#{gauges} seum gauge(s) deleted")

    rebuilt = []
    over = 0
    Game::SwitchLeftovers.deck_owners.each do |player|
      result = Game::RebuildGameDecks.new.call(player:)
      next unless done.(result, "decks of player #{player.token}")

      rebuilt << player if result.value!.recipes.any?
      over += result.value!.over_budget.size
    end
    say.("game decks rebuilt for #{rebuilt.size} player(s); #{over} stored deck(s) still over the budget of #{Game::DeckBuilder.budget}")

    closed = Game::SwitchLeftovers.stranded_trade_tokens.count { done.(Game::CloseStrandedTrade.new.call(token: it), "trade #{it}") }
    say.("#{closed} stranded trade(s) closed")

    abort "game:switch_to_rules_version_3: could not handle #{failed.join(", ")}; fix them and rerun" if failed.any?

    say.([ ended, gauges, rebuilt.size, closed ].all?(&:zero?) ? "nothing left to do" : "done")
  end

  desc "The switch to rules version 4, the season duel: duels of earlier rules still open are ended and stranded trades closed; idempotent"
  task switch_to_rules_version_4: :environment do
    say = ->(line) { puts "game:switch_to_rules_version_4: #{line}" }
    failed = []
    done = ->(result, what) { result.success? || !failed.push("#{what} (#{result.failure})") }

    ended = Game::SwitchLeftovers.open_duels.count { done.(Game::EndSupersededDuel.new.call(token: it.token), "duel #{it.token}") }
    say.("#{ended} open duel(s) of earlier rules ended")
    closed = Game::SwitchLeftovers.stranded_trade_tokens.count { done.(Game::CloseStrandedTrade.new.call(token: it), "trade #{it}") }
    say.("#{closed} stranded trade(s) closed")

    abort "game:switch_to_rules_version_4: could not handle #{failed.join(", ")}; fix them and rerun" if failed.any?

    say.([ ended, closed ].all?(&:zero?) ? "nothing left to do" : "done")
  end
end
