# Daily puzzles, read straight.
module DailyPixelRecords
  def daily_pixel_puzzles = Game::PixelPuzzle.order(:puzzle_date)
  def daily_pixel_puzzle_count = Game::PixelPuzzle.count
  def daily_pixel_play_count(player = nil) = (player ? Game::PixelPlay.where(player_id: player.id) : Game::PixelPlay).count
  def daily_pixel_attempt_count(player) = Game::PixelPlay.where(player_id: player.id).sum("cardinality(card_season_ids)")

  def daily_pixel_play!(puzzle, player, attempts:, found:, finished: true)
    Game::PixelPlay.create!(player_id: player.id, puzzle_id: puzzle.id, card_season_ids: Array.new(attempts) { 1_000 + it },
      found_at: (Time.current if found), finished_at: (Time.current if finished))
  end
end
