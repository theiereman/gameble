class WarPolicy < ApplicationPolicy
  def show? = player?
end
