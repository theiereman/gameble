class DuelPolicy < ApplicationPolicy
  def show? = player?

  def play? = player? && record.is_a?(Game::Duel) && record.seats.any? { it.player_id == player.id }
end
