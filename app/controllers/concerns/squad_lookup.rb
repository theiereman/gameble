module SquadLookup
  extend ActiveSupport::Concern

  private
    def squad_by_token = Game::Squads::SquadByToken.call(params[:token])

    def redirect_gone_squad
      authorize :squad, :show?
      redirect_to squads_path, alert: Game::Operation.failure_message(:squad_dissolved), status: :see_other
    end

    def load_settings
      @members = Game::Squads::MembersOf.call(@squad)
      @war_seat = Game::Squads::WarSeat.holds?(current_player)
    end

    def render_unavailable_squad
      authorize :squad, :show?
      render "squads/unavailable", status: :not_found
    end
end
