class SquadMembersController < ApplicationController
  include SquadLookup

  layout -> { turbo_frame_request? ? false : "sheet" }

  def show
    @squad = squad_by_token
    return render_unavailable_member if @squad.nil?

    authorize @squad, :member_sheet?, policy_class: SquadPolicy
    @row = Game::Squads::MembersOf.find(@squad, params[:member_token])
    return render_unavailable_member if @row.nil?

    @leads_other = Game::SquadMembership.leader?(current_player, @squad) && @row.player != current_player
    @war_seat = @leads_other && Game::Squads::WarSeat.holds?(@row.player)
  end

  private
    def render_unavailable_member
      authorize :squad, :show? if @squad.nil?
      if turbo_frame_request?
        render "squad_members/unavailable", status: :not_found
      else
        render "squads/unavailable", status: :not_found, layout: "application"
      end
    end
end
