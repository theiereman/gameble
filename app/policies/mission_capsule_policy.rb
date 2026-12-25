class MissionCapsulePolicy < ApplicationPolicy
  def create? = player?
end
