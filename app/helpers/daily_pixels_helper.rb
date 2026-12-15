module DailyPixelsHelper
  def daily_pixel_hour(time) = t("daily_pixels.clock.hour", hour: Game::DailyPixel::ParisTime.call(time).hour)

  def daily_pixel_minute_of_day(time)
    local = Game::DailyPixel::ParisTime.call(time)
    t("daily_pixels.clock.time", hour: local.hour, minute: format("%02d", local.min))
  end

  def daily_pixel_date(date) = l(date, format: t("daily_pixels.screen.date_format"))

  def daily_pixel_attempt_number(game) = game.finished? ? game.attempts.size : game.attempts.size + 1

  def daily_pixel_misses(game) = game.attempts.count { !it.hit }

  def daily_pixel_odds(frame, game, now) = Game::DailyPixel::Reward.call(date: frame.date, misses: daily_pixel_misses(game), now:)

  def daily_pixel_share(weight)
    number_to_percentage(weight * 100.0 / Game::PackRules.call.odds_total, precision: 2, strip_insignificant_zeros: true)
  end

  def daily_pixel_next_line(frame, now)
    return t("daily_pixels.clock.sharp") if frame.step >= Catalog::PixelSteps::COUNT

    time = daily_pixel_hour(frame.next_change)
    frame.step == 1 ? t("daily_pixels.clock.sharpens_from", time:) : t("daily_pixels.clock.sharper_at", time:)
  end

  def daily_pixel_root_data
    { controller: "daily-pixel", daily_pixel_board_url_value: daily_pixel_path,
      daily_pixel_daily_pixel_figure_outlet: ".daily-pixel__figure",
      action: "daily-pixel-snapshot:shown->daily-pixel#snapshotShown turbo:frame-missing->daily-pixel#keepBoard visibilitychange@document->daily-pixel#resume" }
  end
end
