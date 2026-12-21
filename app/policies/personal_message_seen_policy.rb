class PersonalMessageSeenPolicy < ApplicationPolicy
  def create? = player?
end
