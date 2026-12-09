class DropGameDeckCardsEightSlotsCheck < ActiveRecord::Migration[8.1]
  def change
    remove_check_constraint :game_deck_cards, "slot >= 1 AND slot <= 8", name: "game_deck_cards_eight_slots_check", validate: false
  end
end
