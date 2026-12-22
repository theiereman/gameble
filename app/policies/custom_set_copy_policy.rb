class CustomSetCopyPolicy < ApplicationPolicy
  def create? = player?
end
