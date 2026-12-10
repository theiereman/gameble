# Packs counted, read and put back unopened.
module PackReads
  def pack_count(**where) = Game::Pack.where(where).count

  def latest_opened_pack_token(player) = Game::Pack.where(player_id: player.id).order(:opened_at, :id).last.token

  def unopen_all_packs! = Game::Pack.update_all(opened_at: nil)
end
