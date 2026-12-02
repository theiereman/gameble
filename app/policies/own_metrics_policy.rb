class OwnMetricsPolicy < ApplicationPolicy
  def show? = player? && record == player
end
