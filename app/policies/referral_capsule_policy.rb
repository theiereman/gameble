class ReferralCapsulePolicy < ApplicationPolicy
  def create? = player?
end
