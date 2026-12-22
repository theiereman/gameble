# Whatever changes what awaits staff asks for the count to be sent again once its transaction commits.
module StaffQueueStream
  EVENTS = [
    Accounts::PlayerReported, Accounts::ReportsDismissed, Accounts::PlayerBanned, Accounts::VisibilityChanged, Accounts::PlayerDeleted, Accounts::PlayerUnbanned, Accounts::RoleChanged,
    Game::SquadRenamed, Game::SquadNameReviewed, Game::SquadNameConfirmed, Game::SquadNameDismissed,
    Game::SquadLeft, Game::SquadMemberRemoved,
    Game::CustomSetNameKept, Game::CustomSetNameRefused, Game::CustomSetDeleted,
    Game::Market::UndecidedTiesChanged, Game::Market::TieReviewed, Game::Market::TieReopened
  ].freeze

  BATCHES = :staff_queue_batches
  BATCH = AfterCommitBatch.new(BATCHES) { StaffQueueJob.perform_later }

  def self.call(_event) = BATCH.add([ :count ])
end
