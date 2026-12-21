class StaffQueuePolicy < ApplicationPolicy
  def show? = Accounts::ActingStaff.call(player)
end
