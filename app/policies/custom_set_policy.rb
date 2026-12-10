class CustomSetPolicy < ApplicationPolicy
  def create? = player?
  def games? = player?

  def show? = author?
  def update? = author?
  def destroy? = author?

  private
    def author?
      player? && Game::CustomSetByToken.authored_by?(record, player)
    end
end
