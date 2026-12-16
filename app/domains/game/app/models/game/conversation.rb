module Game
  class Conversation < ApplicationRecord
    self.table_name = "game_conversations"

    has_secure_token :token, length: 24

    has_many :messages, class_name: "Game::Message", inverse_of: :conversation, dependent: nil

    def trade? = kind == "trade"
  end
end
