module Game
  # A personal message a player saw, by situation, register and mechanism.
  class PersonalMessageView < ApplicationRecord
    self.table_name = "game_personal_message_views"

    RETAINED_FOR = 30.days
  end
end
