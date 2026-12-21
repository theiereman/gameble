class SquadMembersController < ApplicationController
  include SquadLookup

  layout -> { turbo_frame_request? ? false : "application" }

  def show
    @squad = squad_by_token
    return render_unavailable_member if @squad.nil?

    authorize @squad, :member_profile?, policy_class: SquadPolicy
    @row = Game::Squads::MembersOf.find(@squad, params[:member_token])
    return render_unavailable_member if @row.nil?

    load_member(@row.player)
  end

  private
    def load_member(member)
      @shown = Game::ProfileAccess.visible?(current_player, member)
      @presence = Game::FriendsPresence.of(member)
      @worn_title = Game::WornTitle.call(member) if @shown
      @war_figures = war_figures_of(@row)
      @own = member == current_player
      @trades_closed = helpers.trades_refusal(member) unless @own
      @leads_other = !@own && Game::SquadMembership.leader?(current_player, @squad)
      @war_seat = @leads_other && Game::Squads::WarSeat.holds?(member)
    end

    def war_figures_of(row)
      board = Game::Squads::WarBoard.for(@squad)
      Game::Squads::WarBoard.member_rows([ row ], board).first.figures if board
    end

    def render_unavailable_member
      authorize :squad, :show? if @squad.nil?
      if turbo_frame_request?
        render "squad_members/unavailable", status: :not_found
      else
        render "squads/unavailable", status: :not_found
      end
    end
end
