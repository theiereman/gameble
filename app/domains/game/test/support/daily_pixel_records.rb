# Daily puzzles, read straight.
module DailyPixelRecords
  def daily_pixel_puzzles = Game::PixelPuzzle.order(:puzzle_date)
  def daily_pixel_puzzle_count = Game::PixelPuzzle.count
end
