module Accounts
  module DirectionCommunication
    Message = Data.define(:key, :text)

    def self.at(time = Time.current, locale: I18n.locale)
      key = CommunicationRotation.new(keys).key_at(time)
      Message.new(key:, text: I18n.t("communications.daily.#{key}", locale:)) if key
    end

    def self.keys
      I18n.t("communications.daily", locale: :en).keys.map(&:to_s)
    end
  end
end
