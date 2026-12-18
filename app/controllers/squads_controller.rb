class SquadsController < ApplicationController
  include SquadLookup
  include SquadNameRefusal

  throttle_player to: 5, only: :create, path: -> { squads_path }, alert: "squads.create.throttled"

  before_action :load_squad, only: %i[show record settings]

  def index
    authorize :squad, :index?
    load_directory
  end

  def create
    authorize :squad, :create?

    result = Game::Squads::CreateSquad.new.call(player: current_player, name: params[:name].to_s, visibility: params[:visibility].to_s)
    if result.success?
      flash[:toast_title] = t("squads.create.title")
      flash[:notice] = t("squads.create.text", name: Game::Squads::DisplayName.for(result.value!, current_player))
      redirect_to squad_path(token: result.value!.token), status: :see_other
    else
      refuse_founding(result.failure)
    end
  end

  def show
    authorize :squad, :show?
    return if @header_only

    @members = Game::Squads::MembersOf.call(@squad)
    @connected = Game::Connections.among(current_player, @members.map { it.player.id })
    return unless @viewer_member

    @board = Game::Squads::WarBoard.for(@squad)
    @counters = Game::Squads::WarBoard.member_rows(@members, @board)
    @unpaired_reason = Game::Squads::CurrentWar.unpaired_reason(@squad) unless @board
    @plays_next_war = @board.present? && @board.figures_of(current_player.id).nil?
    @invitable = Game::Squads::InvitableFriends.for(@squad, current_player) if SquadPolicy.new(current_player, @squad).invite?
  end

  def record
    authorize :squad, :show?
    return redirect_to squad_path(token: @squad.token), status: :see_other if @header_only

    @wars = Game::Squads::WarRecord.for(@squad)
  end

  def settings
    authorize @squad, :settings?, policy_class: SquadPolicy
    load_settings
  end

  private
    def load_squad
      @squad = squad_by_token
      if @squad
        @member_count = Game::Squads::MembersOf.count(@squad)
        @viewer_member = Game::SquadMembership.member?(current_player, @squad)
        @war = Game::Squads::CurrentWar.for(@squad) if @viewer_member
        @invitation = Game::Squads::PendingInvitation.for(@squad, current_player) unless @viewer_member
        @header_only = !@squad.public? && !@viewer_member && @invitation.nil?
        return
      end

      render_unavailable_squad
    end

    def load_directory
      @directory = Game::Squads::Directory.call
      @own_squad = Game::SquadMembership.squad_of(current_player)
    end

    def refuse_founding(code)
      refusal = squad_name_refusal(code, params[:name])
      return redirect_to(squads_path, alert: Game::Squads::CreateSquad.failure_message(code), status: :see_other) if refusal.nil?

      @founding_name = params[:name].to_s
      @founding_visibility = params[:visibility].to_s
      @founding_error = refusal
      load_directory
      render :index, status: :unprocessable_content
    end
end
