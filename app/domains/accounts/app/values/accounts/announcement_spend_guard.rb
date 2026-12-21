module Accounts
  module AnnouncementSpendGuard
    DEFAULT_DAILY_LIMIT = 5
    SWITCHED_OFF = "off"
    REFUSALS = %i[announcement_generation_off announcement_limit_reached].freeze

    def self.daily_limit(setting = Rails.configuration.x.anthropic.announcement_daily_limit)
      return DEFAULT_DAILY_LIMIT if setting.blank?
      return 0 if setting.strip.casecmp?(SWITCHED_OFF)

      Integer(setting.strip, 10).clamp(0, nil)
    rescue ArgumentError
      Rails.logger.warn("ANTHROPIC_ANNOUNCEMENT_DAILY_LIMIT #{setting.inspect} is not a whole number: announcement generation is off")
      0
    end

    def self.refusal(now = Time.current)
      limit = daily_limit
      return :announcement_generation_off unless limit.positive?

      :announcement_limit_reached if drafted_on(now.getutc) >= limit
    end

    def self.drafted_on(time)
      start = time.beginning_of_day
      ExceptionalCommunication.where(generated: true, created_at: start...(start + 1.day)).count
    end
  end
end
