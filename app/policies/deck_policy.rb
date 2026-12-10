class DeckPolicy < ApplicationPolicy
  def index? = player?
  def new? = player?
  def create? = player?
  def collection? = player?

  def show? = owner?
  def update? = owner?
  def destroy? = owner?

  private
    def owner?
      player? && Game::DeckByToken.owned_by?(record, player)
    end
end
