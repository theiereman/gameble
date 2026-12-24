class CustomSetFollowPolicy < ApplicationPolicy
  def create? = player?
  def destroy? = player?
end
