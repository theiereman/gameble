class SquadNamesController < ApplicationController
  include SquadLookup
  include SquadNameRefusal

  throttle_player to: 10, only: :update, path: -> { own_squad_path }, alert: "squads.rename.throttled"

  def update
    squad = squad_by_token
    return redirect_gone_squad if squad.nil?

    authorize squad, :rename?, policy_class: SquadPolicy
    result = Game::Squads::RenameSquad.new.call(player: current_player, name: params[:name].to_s)
    if result.success?
      redirect_to squad_settings_path(token: squad.token), notice: t("squads.rename.saved"), status: :see_other
    elsif (refusal = squad_name_refusal(result.failure, params[:name]))
      render_refused_name(squad, refusal)
    else
      redirect_to squad_settings_path(token: squad.token), alert: Game::Squads::RenameSquad.failure_message(result.failure), status: :see_other
    end
  end

  private
    def render_refused_name(squad, refusal)
      @squad = squad
      @member_count = Game::Squads::MembersOf.count(squad)
      @war = Game::Squads::CurrentWar.for(squad)
      load_settings
      @name_value = params[:name].to_s
      @name_error = refusal
      render "squads/settings", status: :unprocessable_content
    end
end
