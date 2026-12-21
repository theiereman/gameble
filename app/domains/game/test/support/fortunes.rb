# Fortunes written straight.
module Fortunes
  def insert_fortunes!(rows) = Game::Fortune.insert_all!(rows)

  def delete_fortunes_of!(player) = Game::Fortune.where(player_id: player.id).delete_all
end
