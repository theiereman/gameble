class DuelPolicy < ApplicationPolicy
  def show? = player?

  def practice? = player?

  def play? = seated?

  def shoot? = seated?

  def pass? = seated?

  private
    def seated? = player? && record.is_a?(Game::Duel) && record.seats.any? { it.player_id == player.id }
end
