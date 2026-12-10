require_relative "player_records"

# Reports against players, and what staff did about players.
module ModerationRecords
  include PlayerRecords

  def report(reported, reporter: stranger(@reporters = (@reporters || 100) + 1), reason: "cheating")
    Accounts::Report.create!(reporter:, reported:, reason:)
  end

  # Every staff action, oldest first, as [ kind, player, staff, reason ].
  def history = Accounts::ModerationAction.order(:id).map { [ it.kind, it.player, it.staff, it.reason ] }
end
