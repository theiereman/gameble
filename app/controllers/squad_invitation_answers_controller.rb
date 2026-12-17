class SquadInvitationAnswersController < ApplicationController
  include SquadLookup

  throttle_player to: 20, only: :create, path: -> { own_squad_path }, alert: "squads.invitation.throttled"

  def create
    squad = squad_by_token
    return redirect_gone_squad if squad.nil?

    invitation = Game::Squads::PendingInvitation.for(squad, current_player)
    return refuse_closed_invitation(squad) if invitation.nil?

    authorize invitation, :answer_invitation?, policy_class: SquadPolicy
    answer = params[:answer].to_s
    result = Game::Squads::AnswerSquadInvitation.new.call(player: current_player, invitation_token: invitation.token, answer:)
    if result.failure?
      flash[:alert] = Game::Squads::AnswerSquadInvitation.failure_message(result.failure)
    elsif answer == "accept"
      flash[:toast_title] = t("squads.join.title")
      flash[:notice] = t("squads.join.text", name: Game::Squads::DisplayName.for(squad, current_player))
    end
    redirect_to squad_path(token: squad.token), status: :see_other
  end

  private
    def refuse_closed_invitation(squad)
      authorize :squad, :show?
      redirect_to squad_path(token: squad.token), alert: Game::Squads::AnswerSquadInvitation.failure_message(:invitation_closed), status: :see_other
    end
end
