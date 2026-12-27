# Finished missions, written, read and counted straight, and the days and weeks that hold the missions a test needs, asked of the calendar.
module MissionRecords
  SEARCHED_FROM = Date.new(2026, 12, 25)
  SEARCHED_DAYS = 400

  # The first of `days` days in a row whose missions, with their week's, include every one of `keys`.
  def mission_day(*keys, days: 1, from: SEARCHED_FROM)
    first_mission_day(from) { |date| (date...date + days).all? { |day| (keys - running_mission_keys_on(day)).empty? } }
  end

  def mission_day_without(*keys, from: SEARCHED_FROM) = first_mission_day(from) { |date| (keys & running_mission_keys_on(date)).empty? }

  # The Monday of the first week whose missions include `key`.
  def mission_week(key, from: SEARCHED_FROM) = mission_day(key, from:).beginning_of_week(:monday)

  def first_mission_day(from, &) = from.upto(from + SEARCHED_DAYS).find(&) || raise("no such day in the #{SEARCHED_DAYS} after #{from}")

  def mission_keys_on(date) = Game::Missions::Calendar.daily(date).map(&:key)
  def week_mission_keys_on(date) = Game::Missions::Calendar.weekly(date.beginning_of_week(:monday)).map(&:key)
  def running_mission_keys_on(date) = mission_keys_on(date) + week_mission_keys_on(date)

  # The mission's figure on its panel line: "3 / 5".
  def mission_progress(player, mission, now: Time.current)
    line = mission_line(Game::Missions::Panel.call(player, bank: Game::BankSummary.call(player, now:), now:), mission)
    "#{line.count} / #{line.target}"
  end

  def mission_line(panel, mission) = (panel.day.lines + panel.week.lines).find { it.key == mission }

  def record_missions(and_run: [], &) = perform_enqueued_jobs(only: [ Game::Missions::CompleteJob, *and_run ], &)
  def record_mission(player, mission) = Game::Missions::CompleteJob.perform_later(player.id, [ mission ], Time.current)

  def mission_completion!(player, mission, day: Time.current.utc.to_date, at: Time.current, pack: nil)
    Game::MissionCompletion.create!(player_id: player.id, mission:, period_start: day, completed_at: at, pack_id: pack&.id)
  end

  def mission_completions(player) = Game::MissionCompletion.where(player_id: player.id).order(:id)
  def mission_completion_count(player) = mission_completions(player).count
  def mission_packs(player) = Game::Pack.where(player_id: player.id, kind: %w[daily_mission weekly_mission])
  def mission_pack_count(player) = mission_packs(player).count
  def mission_completion_jobs = enqueued_jobs.select { it["job_class"] == "Game::Missions::CompleteJob" }
end
