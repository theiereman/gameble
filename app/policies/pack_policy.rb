class PackPolicy < ApplicationPolicy
  def create? = player?

  def show?
    player? && Game::OpenedPackByToken.owned_by?(record, player)
  end
end
