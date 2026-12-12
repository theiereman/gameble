class WelcomePolicy < ApplicationPolicy
  def destroy? = player?
  def seen? = player?
end
