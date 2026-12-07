class ProfileNamePolicy < ApplicationPolicy
  def update? = player?
end
