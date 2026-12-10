module Accounts
  class Feedback < ApplicationRecord
    self.table_name = "accounts_feedbacks"

    FEATURES = FeedbackFeatures::ALL
    MESSAGE_LENGTH = TextLimits::FEEDBACK_MESSAGE

    has_secure_token :token, length: 24

    belongs_to :player, class_name: "Accounts::Player"

    scope :newest_first, -> { order(created_at: :desc, id: :desc) }

    def self.clean(message)
      message.to_s.gsub("\r\n", "\n").strip
    end

    def self.valid_message?(message)
      message.length.between?(1, MESSAGE_LENGTH)
    end
  end
end
