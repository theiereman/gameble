module Accounts
  module DirectionCommunication
    Message = Data.define(:key, :text) do
      def exceptional? = key.start_with?("exceptional:")
    end

    EXCEPTIONAL_WINDOWS = [ 1, 3 ].freeze
    PERSONAL_WINDOW = 2

    def self.at(time = Time.current, locale: I18n.locale)
      exceptional_at(time, locale:) || daily_at(time, locale:)
    end

    def self.personal_window?(time = Time.current)
      CommunicationRotation.window_number(time) % 4 == PERSONAL_WINDOW
    end

    def self.window_start(time = Time.current)
      Time.at(CommunicationRotation.window_number(time) * CommunicationRotation::WINDOW).utc
    end

    def self.keys
      I18n.t("communications.daily", locale: :en).keys.map(&:to_s)
    end

    def self.daily_at(time, locale:)
      key = CommunicationRotation.new(keys).key_at(time)
      Message.new(key:, text: I18n.t("communications.daily.#{key}", locale:)) if key
    end

    def self.exceptional_at(time, locale:)
      return unless EXCEPTIONAL_WINDOWS.include?(CommunicationRotation.window_number(time) % 4)

      communication = ExceptionalCommunications.active_at(time) or return
      Message.new(key: "exceptional:#{communication.token}", text: communication.text(locale))
    end
  end
end
