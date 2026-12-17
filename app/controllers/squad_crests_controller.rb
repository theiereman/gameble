class SquadCrestsController < ApplicationController
  throttle_player to: 10, only: :update, path: -> { own_squad_path }, alert: "squads.crest.throttled"

  def edit
    squad = Game::Squads::SquadByToken.call(params[:token])
    return unavailable_squad if squad.nil?

    authorize squad, :crest?, policy_class: SquadPolicy
    show_editor(squad, Game::Squads::CrestPieces.of(squad))
  end

  def update
    squad = Game::Squads::SquadByToken.call(params[:token])
    return gone_squad if squad.nil?

    authorize squad, :crest?, policy_class: SquadPolicy
    result = Game::Squads::SetSquadCrest.new.call(player: current_player, crest: submitted_crest)
    if result.success?
      redirect_to squad_settings_path(token: squad.token), notice: t("squads.crest.saved"), status: :see_other
    elsif result.failure == :invalid_squad_crest
      @failed = true
      show_editor(squad, Game::Squads::CrestPieces.submitted(submitted_crest, over: Game::Squads::CrestPieces.of(squad)), status: :unprocessable_content)
    else
      redirect_to squad_settings_path(token: squad.token), alert: Game::Squads::SetSquadCrest.failure_message(result.failure), status: :see_other
    end
  end

  private
    def show_editor(squad, choice, status: :ok)
      @squad = squad
      @choice = choice
      @saved = Game::Squads::CrestPieces.of(squad)
      render :edit, status:
    end

    def submitted_crest
      fields = params[:crest].respond_to?(:key?) ? params[:crest] : {}
      Game::Squads::CrestPieces::CHOICES.keys.index_with { fields[it].to_s }
    end

    def unavailable_squad
      authorize :squad, :show?
      render "squads/unavailable", status: :not_found
    end

    def gone_squad
      authorize :squad, :show?
      redirect_to squads_path, alert: Game::Squads::SetSquadCrest.failure_message(:squad_dissolved), status: :see_other
    end
end
