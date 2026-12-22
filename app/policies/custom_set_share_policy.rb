class CustomSetSharePolicy < ApplicationPolicy
  def create? = player?
  def destroy? = player?
end
