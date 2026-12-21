module Game
  class Squad < ApplicationRecord
    self.table_name = "game_squads"

    has_secure_token :token, length: 24

    has_many :members, class_name: "Game::SquadMember", inverse_of: :squad, dependent: nil

    has_many :invitations, class_name: "Game::SquadInvitation", inverse_of: :squad, dependent: nil

    scope :live, -> { where(dissolved_at: nil) }

    def dissolved? = dissolved_at.present?
    def public? = visibility == "public"
    def full? = members.count >= Squads::MAX_MEMBERS
  end
end
