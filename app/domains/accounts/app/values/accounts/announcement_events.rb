module Accounts
  module AnnouncementEvents
    FALLBACK_KEYS = { "season_published" => "communications.fallbacks.season_published" }.freeze
    SUBJECT = /\A[1-9]\d{0,5}\z/

    def self.event(kind, subject) = "#{kind}:#{subject}"

    def self.known?(event)
      kind, subject = event.to_s.split(":", 2)
      FALLBACK_KEYS.key?(kind) && SUBJECT.match?(subject.to_s)
    end

    def self.fallback(event)
      return unless known?(event)

      key = FALLBACK_KEYS.fetch(event.split(":").first)
      { french: I18n.t(key, locale: :fr), english: I18n.t(key, locale: :en) }
    end
  end
end
