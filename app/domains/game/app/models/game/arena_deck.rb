module Game
  class ArenaDeck < ApplicationRecord
    self.table_name = "game_arena_decks"

    NAME_LIMIT = 24

    has_secure_token :token, length: 24

    def complete? = card_ids.size == DuelRules.arena::DECK_SIZE
  end
end
