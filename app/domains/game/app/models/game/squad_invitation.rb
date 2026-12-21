module Game
  class SquadInvitation < ApplicationRecord
    self.table_name = "game_squad_invitations"

    STATUSES = %w[pending accepted ignored expired void].freeze

    has_secure_token :token, length: 24

    belongs_to :squad, class_name: "Game::Squad"

    scope :pending, -> { where(status: "pending") }
    scope :waiting, ->(now = Time.current) { pending.where(expires_at: now..) }
  end
end
