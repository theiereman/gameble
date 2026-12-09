module Game
  # Jobs already enqueued under this name still run; remove it one release after the move.
  class CheckMarketHealthJob < Market::CheckMarketHealthJob
  end
end
