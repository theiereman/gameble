module Game
  class ConversationRead < ApplicationRecord
    self.table_name = "game_conversation_reads"

    belongs_to :conversation, class_name: "Game::Conversation"
  end
end
