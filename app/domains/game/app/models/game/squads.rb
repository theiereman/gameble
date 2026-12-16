module Game
  module Squads
    MAX_MEMBERS = 5
    SQUAD_CHANGE_COOLDOWN = 1.hour
    INVITATION_LIFETIME = 7.days
    MAX_PENDING_INVITATIONS = 10
    NAME_LENGTH = 3..24
    RENAMES_PER_DAY = 3
    NAME_REVIEW_TIMEOUT = 15.minutes
    NAME_RETRIES_PER_RUN = 20
    HIDDEN_NAME_REVIEWS = %w[flagged confirmed].freeze
    VISIBILITIES = %w[public private].freeze
    PAIRING_WINDOW = 24.hours
    SETTLEMENT_GRACE = 5.minutes
    FIRST_WAR_MONDAY = Time.utc(2099, 1, 5)
    ACTIVE_MEMBERS_NEEDED = 2

    def self.week_start(time) = time.getutc.beginning_of_week
  end
end
