class SquadsController < ApplicationController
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
    @members = Game::Squads::MembersOf.call(@squad)
    @connected = Game::Connections.among(current_player, @members.map { it.player.id })
    return unless @viewer_member

    @board = Game::Squads::WarBoard.for(@squad)
    @counters = Game::Squads::WarBoard.member_rows(@members, @board)
    @sat_out = Game::Squads::CurrentWar.sat_out_reason(@squad) || :odd unless @board
    @plays_next_war = @board.present? && @board.figures_of(current_player.id).nil?
  end

  def record
    authorize :squad, :show?
    @wars = Game::Squads::WarRecord.for(@squad)
  end

  def settings
    authorize @squad, :settings?, policy_class: SquadPolicy
    @members = Game::Squads::MembersOf.call(@squad)
    @war_seat = Game::Squads::WarSeat.holds?(current_player)
  end

  private
    helper_method :founding_error

    def founding_error = @founding_error

    def load_squad
      @squad = Game::Squads::SquadByToken.call(params[:token])
      if @squad
        @member_count = Game::Squads::MembersOf.count(@squad)
        @viewer_member = Game::SquadMembership.member?(current_player, @squad)
        @war = Game::Squads::CurrentWar.for(@squad) if @viewer_member
        return
      end

      authorize :squad, :show?
      render "squads/unavailable", status: :not_found
    end

    def load_directory
      @directory = Game::Squads::Directory.call
      @own_squad = Game::SquadMembership.squad_of(current_player)
    end

    def refuse_founding(code)
      reason = founding_reason(code)
      return redirect_to(squads_path, alert: Game::Squads::CreateSquad.failure_message(code), status: :see_other) if reason.nil?

      @founding_name = params[:name].to_s
      @founding_visibility = params[:visibility].to_s
      @founding_error = founding_message(reason)
      load_directory
      render :index, status: :unprocessable_content
    end

    def founding_message(reason)
      { taken: t("squads.name.taken"), too_short: t("squads.name.too_short"), too_long: t("squads.name.too_long"), invalid: t("squads.name.invalid") }.fetch(reason)
    end

    def founding_reason(code)
      case code
      when :squad_name_taken then :taken
      when :invalid_squad_name then Game::Squads::NameRules.refusal(params[:name]) || :invalid
      end
    end
end
