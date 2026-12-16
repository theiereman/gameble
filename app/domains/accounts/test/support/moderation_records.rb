require_relative "player_records"

# Reports against players and what staff did about players.
module ModerationRecords
  include PlayerRecords

  def report(reported, reporter: stranger(@reporters = (@reporters || 100) + 1), reason: "cheating")
    Accounts::Report.create!(reporter:, reported:, reason:)
  end

  # Every staff action, oldest first, as [ kind, player, staff, reason ].
  def history = Accounts::ModerationAction.order(:id).map { [ it.kind, it.player, it.staff, it.reason ] }

  def purge_reports(player_ids)
    Accounts::Report.where(reported_id: player_ids).or(Accounts::Report.where(reporter_id: player_ids)).delete_all
  end

  def purge_moderation_actions(player_ids) = Accounts::ModerationAction.where(player_id: player_ids).delete_all
  def record_moderation_action!(**attributes) = Accounts::ModerationAction.create!(**attributes)
  def moderation_action_count = Accounts::ModerationAction.count
  def last_moderation_kind(player) = Accounts::ModerationAction.where(player:).order(:id).last.kind
  def unhandled_report_count = Accounts::Report.unhandled.count
  def sole_report = Accounts::Report.sole
  def awaiting_report_against?(player) = Accounts::Report.where(reported: player, handled_at: nil).exists?
  def handle_all_reports! = Accounts::Report.update_all(handled_at: Time.current)

  def report_at!(reported, reporter:, reason:, created_at:)
    Accounts::Report.create!(reporter:, reported:, reason:, created_at:)
  end

  def report_count = Accounts::Report.count

  def report_count_between(reporter:, reported:) = Accounts::Report.where(reporter_id: reporter.id, reported_id: reported.id).count

  def squad_name_report!(reported:, reporter:, token:, text:, created_at: Time.current)
    Accounts::Report.create!(reporter:, reported:, reason: "inappropriate_name", subject_kind: "squad_name", subject_token: token, subject_text: text, created_at:)
  end

  def unhandled_squad_name_report_count = Accounts::Report.unhandled.where(subject_kind: "squad_name").count
  def awaiting_profile_report_against?(player) = Accounts::Report.unhandled.exists?(reported: player, subject_kind: "profile")
end
