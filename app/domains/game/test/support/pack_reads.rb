# Packs counted, read and put back unopened.
module PackReads
  def pack_count(player = nil, **where) = Game::Pack.where(player ? where.merge(player_id: player.id) : where).count

  def opened_pack_count(player, **where) = Game::Pack.where(player_id: player.id, **where).where.not(opened_at: nil).count

  def latest_opened_pack_token(player) = Game::Pack.where(player_id: player.id).order(:opened_at, :id).last.token

  def oldest_pack(player) = Game::Pack.where(player_id: player.id).order(:available_at).first

  def unopen_all_packs! = Game::Pack.update_all(opened_at: nil)

  def bank_size = Game::Pack::BANK_SIZE

  def bonus_pack_size = Game::Pack::BONUS_SIZE
end
