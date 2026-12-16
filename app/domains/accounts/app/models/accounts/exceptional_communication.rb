module Accounts
  class ExceptionalCommunication < ApplicationRecord
    self.table_name = "accounts_exceptional_communications"

    TEXT_LENGTH = TextLimits::EXCEPTIONAL_COMMUNICATION_TEXT

    has_secure_token :token, length: 24

    scope :published, -> { where.not(published_at: nil) }
    scope :awaiting_validation, -> { where(generated: true, published_at: nil) }
    scope :newest_first, -> { order(created_at: :desc, id: :desc) }

    def self.stream_name
      "Accounts::ExceptionalCommunications"
    end

    def self.clean(text)
      text.to_s.gsub(/\s+/, " ").strip
    end

    def self.valid_text?(text)
      text.length.between?(1, TEXT_LENGTH)
    end

    def to_param
      token
    end

    def text(locale = I18n.locale)
      locale.to_s == "fr" ? text_fr : text_en
    end

    def published?
      published_at.present?
    end

    def repeating?
      repeat_every_days.present?
    end

    # The start of the stretch of days showing it at this time, or nil when it is not showing.
    def activation_at(time)
      return unless published?

      repeating? ? occurrence_start(time) : single_start(time)
    end

    private
      def single_start(time)
        start = starts_on ? midnight(starts_on) : published_at
        return if time < start
        return if ends_on && time >= midnight(ends_on + 1)

        start
      end

      def occurrence_start(time)
        elapsed = (time.getutc.to_date - starts_on).to_i
        return if elapsed.negative?

        occurrence, into = elapsed.divmod(repeat_every_days)
        first_day = starts_on + (occurrence * repeat_every_days)
        return if into >= repeat_for_days
        return if repeat_until && first_day > repeat_until

        midnight(first_day)
      end

      def midnight(date)
        Time.utc(date.year, date.month, date.day)
      end
  end
end
