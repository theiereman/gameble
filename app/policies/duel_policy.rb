class DuelPolicy < ApplicationPolicy
  def show? = player?

  def practice? = player?

  def play? = seated?

  def shoot? = seated?

  def pass? = seated?

  def see? = seated?

  def challenge? = player?

  def accept? = role == "opponent"

  def refuse? = role == "opponent"

  def cancel? = role == "challenger"

  def launch? = role == "challenger"

  def withdraw? = role == "challenger"

  private
    def role = record.is_a?(Game::Duel) && player ? record.seat_of(player)&.role : nil

    def seated? = player? && record.is_a?(Game::Duel) && record.seats.any? { it.player_id == player.id }
end
