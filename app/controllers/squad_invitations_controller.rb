class SquadInvitationsController < ApplicationController
  include SquadLookup

  throttle_player to: 20, only: :create, path: -> { own_squad_path }, alert: "squads.invite.throttled"

  def create
    squad = squad_by_token
    return redirect_gone_squad if squad.nil?

    authorize squad, :invite?, policy_class: SquadPolicy
    result = Game::Squads::InviteToSquad.new.call(player: current_player, invitee_token: params[:invitee])
    return redirect_to(squad_path(token: squad.token), alert: Game::Squads::InviteToSquad.failure_message(result.failure), status: :see_other) if result.failure?

    respond_to do |format|
      format.turbo_stream { render turbo_stream: invited_row_stream(squad) }
      format.html { redirect_to squad_path(token: squad.token), status: :see_other }
    end
  end

  private
    def invited_row_stream(squad)
      row_id = helpers.squad_invite_row_id(params[:invitee])
      row = Game::Squads::InvitableFriends.for(squad, current_player).find { it.player.token == params[:invitee] }
      row ? turbo_stream.replace(row_id, partial: "squads/invite_row", locals: { squad:, row: }) : turbo_stream.remove(row_id)
    end
end
