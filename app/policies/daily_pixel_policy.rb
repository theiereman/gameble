class DailyPixelPolicy < ApplicationPolicy
  def show? = player?
end
