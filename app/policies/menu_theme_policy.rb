class MenuThemePolicy < ApplicationPolicy
  def update? = player?
end
