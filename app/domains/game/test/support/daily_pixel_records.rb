# Daily puzzles, read straight.
module DailyPixelRecords
  def daily_pixel_puzzles = Game::PixelPuzzle.order(:puzzle_date)
  def daily_pixel_puzzle_count = Game::PixelPuzzle.count
  def daily_pixel_play_count(player = nil) = (player ? Game::PixelPlay.where(player_id: player.id) : Game::PixelPlay).count
  def daily_pixel_attempt_count(player) = Game::PixelPlay.where(player_id: player.id).sum("cardinality(card_season_ids)")
end
