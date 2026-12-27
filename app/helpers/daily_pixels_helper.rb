module DailyPixelsHelper
  UNVEIL_CANVAS = 336

  def daily_pixel_hour(time) = t("daily_pixels.clock.hour", hour: Game::DailyPixel::ParisTime.call(time).hour)

  def daily_pixel_minute_of_day(time)
    local = Game::DailyPixel::ParisTime.call(time)
    t("daily_pixels.clock.time", hour: local.hour, minute: format("%02d", local.min))
  end

  def daily_pixel_date(date) = l(date, format: t("daily_pixels.screen.date_format"))

  def daily_pixel_attempt_number(game) = game.finished? ? game.attempts.size : game.attempts.size + 1

  def daily_pixel_unveil_sizes = DailyPixelCover::GRIDS

  def daily_pixel_coming_line = Game::DailyPixel::Launch.pending? ? t("daily_pixels.show.launch") : t("daily_pixels.show.coming")

  def daily_pixel_capsule_label(game) = game.failed? ? t("daily_pixels.hub.capsule_consolation") : t("daily_pixels.hub.capsule_won")

  def daily_pixel_collect_label(game) = game.failed? ? t("daily_pixels.hub.collect_consolation") : t("daily_pixels.hub.collect_pixel")

  def daily_pixel_misses(game) = game.attempts.count { !it.hit }

  def daily_pixel_odds(frame, game, now) = Game::DailyPixel::Reward.call(date: frame.date, misses: daily_pixel_misses(game), now:)

  GAUGE_SEGMENTS = 20

  def daily_pixel_gauge_percent(frame, game, now)
    Game::DailyPixel::Reward.gauge_percent(date: frame.date, misses: daily_pixel_misses(game), now:)
  end

  def daily_pixel_gauge_segments(percent) = Array.new(GAUGE_SEGMENTS) { |index| index < (percent * GAUGE_SEGMENTS / 100.0).ceil }

  def daily_pixel_legendary_weight(frame, game, now) = daily_pixel_odds(frame, game, now).find { it.rarity.to_s == "legendary" }.weight

  def daily_pixel_share(weight)
    number_to_percentage(weight * 100.0 / Game::PackRules.call.odds_total, precision: 2, strip_insignificant_zeros: true)
  end

  def daily_pixel_percent(weight)
    percent = weight * 100.0 / Game::PackRules.call.odds_total
    number_to_percentage(percent, precision: percent < 1 ? 2 : (percent < 10 ? 1 : 0))
  end

  def daily_pixel_figure_text(weight)
    number_with_precision(weight * 100.0 / Game::PackRules.call.odds_total, precision: 2).rjust(5, "0")
  end

  def daily_pixel_figure_digits = (0..9).to_a.join("\n")

  def daily_pixel_score(game)
    return t("daily_pixels.show.score_failed", total: game.slots.size) unless game.found?

    t("daily_pixels.show.score_found", attempts: game.attempts.size, total: game.slots.size, time: daily_pixel_minute_of_day(game.found_at))
  end

  def daily_pixel_result_line(game)
    t("daily_pixels.show.result_line", result: game.found? ? t("daily_pixels.show.result_found") : t("daily_pixels.show.result_failed"), score: daily_pixel_score(game))
  end

  def daily_pixel_count_line(game)
    return t("daily_pixels.show.attempt_count_found", attempts: game.attempts.size, total: game.slots.size) if game.found?
    return t("daily_pixels.show.attempt_count_failed", total: game.slots.size) if game.failed?

    t("daily_pixels.show.attempt_count", number: daily_pixel_attempt_number(game), total: game.slots.size)
  end

  def daily_pixel_next_puzzle_line(frame) = t("daily_pixels.clock.next_puzzle_at", time: daily_pixel_hour((frame.date + 1).in_time_zone("UTC")))

  def daily_pixel_squares_label(game)
    misses = t("daily_pixels.share.squares_misses", count: daily_pixel_misses(game))
    game.found? ? "#{misses}#{t("daily_pixels.share.squares_found")}" : misses
  end

  def daily_pixel_result_squares(game)
    game.result_squares.map { it ? "🟩" : "🟧" }.join + "⬛" * (game.slots.size - game.attempts.size)
  end

  def daily_pixel_share_lines(frame, game)
    [ t("daily_pixels.share.title", date: daily_pixel_date(frame.date)), daily_pixel_result_squares(game), daily_pixel_score(game), daily_pixel_url ]
  end

  def daily_pixel_share_text(frame, game) = daily_pixel_share_lines(frame, game).join("\n")

  def daily_pixel_numbers_rows(game, numbers)
    own = game.found? ? game.attempts.size : nil
    rows = numbers.found_at.each_with_index.map { |count, index| { label: (index + 1).to_s, count:, own: own == index + 1 } }
    rows << { label: "✕", count: numbers.failed, own: game.failed? }
  end

  def daily_pixel_next_line(frame)
    return t("daily_pixels.clock.sharp") if frame.step >= Catalog::PixelSteps::COUNT

    time = daily_pixel_hour(frame.next_change)
    frame.step == 1 ? t("daily_pixels.clock.sharpens_from", time:) : t("daily_pixels.clock.sharper_at", time:)
  end

  def daily_pixel_hub_next_line(frame) = t("daily_pixels.hub.sharper_at", time: daily_pixel_hour(frame.next_change))

  def daily_pixel_next_puzzle_in(frame, now)
    minutes = (((frame.date + 1).in_time_zone("UTC") - now) / 60).ceil.clamp(0, nil)
    t("daily_pixels.hub.next_puzzle_in", time: t("daily_pixels.clock.time", hour: minutes / 60, minute: format("%02d", minutes % 60)))
  end

  def daily_pixel_root_data
    { controller: "daily-pixel", daily_pixel_url_value: daily_pixel_path,
      daily_pixel_daily_pixel_figure_outlet: ".daily-pixel__figure",
      action: "daily-pixel-snapshot:shown->daily-pixel#snapshotShown turbo:frame-missing->daily-pixel#boardMissing turbo:frame-load->daily-pixel#boardLoaded visibilitychange@document->daily-pixel#resume" }
  end
end
