module Game
  # The personal message the hub shows a player in the personal window of the day, with the day it belongs to and whether the player already saw it that day.
  module HubPersonalMessage
    Shown = Data.define(:template, :window_start, :seen)

    def self.call(player, locale:, now: Time.current)
      return unless I18n.exists?("#{PersonalTemplates::KEY_PREFIX}.templates", locale)

      facts = PlayerWeekFacts.call(player, locale:, now:) or return
      window_start = PersonalMessageChoice.window_start(now)
      template = PersonalMessageChoice.call(player:, facts:, window_start:, locale:) or return
      Shown.new(template:, window_start:, seen: seen_in_window?(player, template, window_start))
    end

    def self.seen_in_window?(player, template, window_start)
      mechanism = PersonalMessageChoice::Mechanism.new(template.situation, template.register, template.mechanism)
      PersonalMessageHistory.call(player, from: window_start, before: window_start + PersonalMessageChoice::WINDOW).key?(mechanism)
    end

    private_class_method :seen_in_window?
  end
end
