class SquadPolicy < ApplicationPolicy
  def index? = player?

  def show? = player?

  def settings? = player? && Game::SquadMembership.member?(player, record)

  def member_profile? = settings?

  def create? = standing? && Game::SquadMembership.squad_of(player).nil?

  def join? = create? && record.present? && !record.dissolved? && record.public?

  def leave? = player? && Game::SquadMembership.squad_of(player).present?

  def hand_over? = leader?

  def visibility? = leader?

  def rename? = leader?

  def crest? = leader?

  def invite? = leader? && !record.full?

  def remove? = leader?

  def answer_invitation? = standing? && record.present? && record.invitee_id == player.id && record.status == "pending"

  private
    def leader? = standing? && record.present? && !record.dissolved? && Game::SquadMembership.leader?(player, record)

    def standing? = player? && !player.removed?
end
