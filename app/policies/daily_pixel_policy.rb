class DailyPixelPolicy < ApplicationPolicy
  def show? = player?
  def panel? = player?
  def search? = player?
  def answer? = player?
  def collect? = player?
end
