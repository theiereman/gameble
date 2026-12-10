# Reports and staff actions counted and removed, for tests that commit for real.
module ModerationCleanup
  def report_count(reporter:, reported:) = Accounts::Report.where(reporter_id: reporter.id, reported_id: reported.id).count

  def purge_reports(player_ids)
    Accounts::Report.where(reported_id: player_ids).or(Accounts::Report.where(reporter_id: player_ids)).delete_all
  end

  def purge_moderation_actions(player_ids) = Accounts::ModerationAction.where(player_id: player_ids).delete_all
end
