module ApplicationHelper
  def season_title(season) = SeasonTitle.call(season&.name(I18n.locale))

  def local_time_patterns
    { local_time_clock: t("local_time.clock"), local_time_with_day: t("local_time.with_day"), local_time_with_weekday: t("local_time.with_weekday") }
  end
end
