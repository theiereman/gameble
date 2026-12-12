# A test that commits for real leaves the pending wanted refreshes of its events, which no job clears here.
module WantedRefreshIsolation
  def forget_pending_wanted_refreshes = Game::Market::PendingWantedRefresh.delete_all
end
