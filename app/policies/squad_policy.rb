class SquadPolicy < ApplicationPolicy
  def index? = player?

  def show? = player?

  def settings? = player? && Game::SquadMembership.member?(player, record)

  def create? = standing? && Game::SquadMembership.squad_of(player).nil?

  def join? = create? && record.present? && !record.dissolved? && record.public?

  def leave? = player? && Game::SquadMembership.squad_of(player).present?

  def hand_over? = standing? && record.present? && !record.dissolved? && Game::SquadMembership.leader?(player, record)

  private
    def standing? = player? && !player.removed?
end
