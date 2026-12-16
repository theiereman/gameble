module Game
  class Message < ApplicationRecord
    self.table_name = "game_messages"

    has_secure_token :token, length: 24

    belongs_to :conversation, class_name: "Game::Conversation", inverse_of: :messages

    scope :shown_to, ->(player) { where(hidden_at: nil).or(where(author_id: player.id)) }
  end
end
