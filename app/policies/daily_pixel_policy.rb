class DailyPixelPolicy < ApplicationPolicy
  def show? = player?
  def search? = player?
  def answer? = player?
end
