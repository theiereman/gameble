class StaffQueueTiePolicy < ApplicationPolicy
  def linked? = Accounts::ActingStaff.call(player)
  def unlinked? = Accounts::ActingStaff.call(player)
end
