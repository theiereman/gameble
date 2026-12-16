class StaffQueueNamePolicy < ApplicationPolicy
  def keep? = Accounts::ActingStaff.call(player)
  def decline? = Accounts::ActingStaff.call(player)
end
