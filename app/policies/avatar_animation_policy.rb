class AvatarAnimationPolicy < ApplicationPolicy
  def update? = player?
end
