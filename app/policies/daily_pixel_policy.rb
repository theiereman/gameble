class DailyPixelPolicy < ApplicationPolicy
  def show? = player?
  def panel? = player?
  def search? = player?
  def answer? = player?
end
