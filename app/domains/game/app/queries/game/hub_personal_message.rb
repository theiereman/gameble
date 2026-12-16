module Game
  # The personal message the hub shows a player in the personal window of the day, with the day it belongs to.
  module HubPersonalMessage
    Shown = Data.define(:template, :window_start)

    def self.call(player, locale:, now: Time.current)
      return unless I18n.exists?("#{PersonalTemplates::KEY_PREFIX}.templates", locale)

      facts = PlayerWeekFacts.call(player, locale:, now:) or return
      window_start = PersonalMessageChoice.window_start(now)
      template = PersonalMessageChoice.call(player:, facts:, window_start:, locale:) or return
      Shown.new(template:, window_start:)
    end
  end
end
