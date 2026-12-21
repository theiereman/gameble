class ServiceNoteFoldPolicy < ApplicationPolicy
  def create? = player?
end
