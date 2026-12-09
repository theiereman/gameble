module Game
  # Jobs already enqueued under this name still run; remove it one release after the move.
  class OpenArchiveAuctionsJob < Market::OpenArchiveAuctionsJob
  end
end
