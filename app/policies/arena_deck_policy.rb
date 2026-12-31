class ArenaDeckPolicy < ApplicationPolicy
  def index? = player?
  def new? = player?
  def create? = player?

  def edit? = found?
  def update? = found?
  def destroy? = found?

  private
    def found? = player? && record.is_a?(Game::SeasonDecks::Deck)
end
