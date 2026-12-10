# The market's jobs still reachable under their former names.
module MarketJobAliases
  def run_former_archive_stocks_job = Game::ArchiveStocksJob.perform_now
end
