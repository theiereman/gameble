module Accounts
  module ExceptionalCommunicationWriting
    MAX_REPEAT_DAYS = 3650
    DATE_FORMAT = /\A\d{4}-\d{2}-\d{2}\z/

    private

    def validate_texts(text_fr:, text_en:)
      texts = { text_fr: ExceptionalCommunication.clean(text_fr), text_en: ExceptionalCommunication.clean(text_en) }
      texts.values.all? { ExceptionalCommunication.valid_text?(it) } ? Success(texts) : Failure(:invalid_communication_text)
    end

    def validate_schedule(starts_on:, ends_on:, repeat_every_days:, repeat_for_days:, repeat_until:)
      schedule = {
        starts_on: parse_date(starts_on), ends_on: parse_date(ends_on), repeat_until: parse_date(repeat_until),
        repeat_every_days: parse_days(repeat_every_days), repeat_for_days: parse_days(repeat_for_days)
      }
      coherent_schedule?(schedule) ? Success(schedule) : Failure(:invalid_communication_schedule)
    end

    def coherent_schedule?(schedule)
      return false if schedule.values.include?(:invalid)

      every, span = schedule.values_at(:repeat_every_days, :repeat_for_days)
      starts_on, ends_on, repeat_until = schedule.values_at(:starts_on, :ends_on, :repeat_until)
      return false if starts_on && ends_on && ends_on < starts_on
      return repeat_until.nil? unless every || span

      every && span && every.positive? && span.positive? && span <= every &&
        starts_on && ends_on.nil? && (repeat_until.nil? || repeat_until >= starts_on)
    end

    def parse_date(value)
      return if value.blank?
      return value if value.is_a?(Date)

      value.to_s.strip.match?(DATE_FORMAT) ? Date.iso8601(value.to_s.strip) : :invalid
    rescue Date::Error
      :invalid
    end

    def parse_days(value)
      return if value.blank?

      Integer(value.to_s.strip, 10).then { it.between?(1, MAX_REPEAT_DAYS) ? it : :invalid }
    rescue ArgumentError
      :invalid
    end

    def require_communication(communication)
      communication.is_a?(ExceptionalCommunication) && communication.persisted? ? Success(communication) : Failure(:communication_not_found)
    end

    def publish_change(event)
      publish(event, stream_name: ExceptionalCommunication.stream_name)
    end
  end
end
