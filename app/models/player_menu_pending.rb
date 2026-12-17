# The player chip's one badge: the invitations waiting, the rewards to claim and, for staff, what awaits a staff decision.
module PlayerMenuPending
  def self.call(player, staff_queue_count: nil)
    Game::InvitationsWaiting.call(player) + Game::UnclaimedAchievements.count(player) + (staff_queue_count || staff_queue_waiting(player))
  end

  def self.staff_queue_waiting(player)
    StaffQueuePolicy.new(player, :staff_queue).show? ? StaffQueue.count : 0
  end
end
