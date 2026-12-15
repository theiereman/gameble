class OwnMetricsPolicy < ApplicationPolicy
  def show? = player? && record == player

  def public? = !show?
end
