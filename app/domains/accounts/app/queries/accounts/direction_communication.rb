module Accounts
  module DirectionCommunication
    Message = Data.define(:key, :text, :number, :note_id) do
      def exceptional? = key.start_with?("exceptional:")
    end

    FIRST_NOTE_DAY = Time.utc(2026, 12, 1)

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

    def self.number_at(time)
      [ CommunicationRotation.window_number(time) - CommunicationRotation.window_number(FIRST_NOTE_DAY) + 1, 1 ].max
    end

    def self.keys
      I18n.t("communications.daily", locale: :en).keys.map(&:to_s)
    end

    def self.daily_at(time, locale:)
      key = CommunicationRotation.new(keys).key_at(time)
      return unless key

      Message.new(key:, text: I18n.t("communications.daily.#{key}", locale:), number: number_at(time), note_id: "window:#{window_start(time).to_i}")
    end

    def self.exceptional_at(time, locale:)
      return unless EXCEPTIONAL_WINDOWS.include?(CommunicationRotation.window_number(time) % 4)

      communication = ExceptionalCommunications.active_at(time) or return
      key = "exceptional:#{communication.token}"
      first_window = communication.activation_at(time).utc.beginning_of_day + CommunicationRotation::WINDOW
      Message.new(key:, text: communication.text(locale), number: number_at(first_window), note_id: key)
    end
  end
end
