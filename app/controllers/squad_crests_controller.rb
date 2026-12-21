class SquadCrestsController < ApplicationController
  include SquadLookup

  throttle_player to: 10, only: :update, path: -> { own_squad_path }, alert: "squads.crest.throttled"

  def edit
    squad = squad_by_token
    return render_unavailable_squad if squad.nil?

    authorize squad, :crest?, policy_class: SquadPolicy
    saved = Game::Squads::CrestPieces.of(squad)
    show_editor(squad, saved, saved:)
  end

  def update
    squad = squad_by_token
    return redirect_gone_squad if squad.nil?

    authorize squad, :crest?, policy_class: SquadPolicy
    crest = submitted_crest
    result = Game::Squads::SetSquadCrest.new.call(player: current_player, crest:)
    if result.success?
      redirect_to squad_settings_path(token: squad.token), notice: t("squads.crest.saved"), status: :see_other
    elsif result.failure == :invalid_squad_crest
      @failed = true
      saved = Game::Squads::CrestPieces.of(squad)
      show_editor(squad, Game::Squads::CrestPieces.submitted(crest, over: saved), saved:, status: :unprocessable_content)
    else
      redirect_to squad_settings_path(token: squad.token), alert: Game::Squads::SetSquadCrest.failure_message(result.failure), status: :see_other
    end
  end

  private
    def show_editor(squad, choice, saved:, status: :ok)
      @squad = squad
      @choice = choice
      @saved = saved
      render :edit, status:
    end

    def submitted_crest
      fields = params[:crest].respond_to?(:key?) ? params[:crest] : {}
      Game::Squads::CrestPieces::CHOICES.keys.index_with { fields[it].to_s }
    end
end
