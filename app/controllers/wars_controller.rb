class WarsController < ApplicationController
  include Pagy::Method

  DUELS_PAGE_SIZE = 10

  def show
    authorize :war, :show?

    squad = Game::SquadMembership.squad_of(current_player)
    return redirect_to squads_path unless squad

    @board = Game::Squads::WarBoard.for(squad)
    return redirect_to squad_path(token: squad.token) unless @board

    @connected = Game::Connections.among(current_player, @board.ours.members.map { it.player.id } + @board.theirs.members.map { it.player.id })
    @pagy, @duels = war_duels
    @challenges = WarChallenges.new(current_player, @board, friends: @connected)
  end

  private
    def war_duels
      duels = Game::Squads::WarDuels.of(@board.war)
      last = [ duels.size.ceildiv(DUELS_PAGE_SIZE), 1 ].max
      pagy, page = pagy(:offset, duels, limit: DUELS_PAGE_SIZE, page: params[:page].to_s.to_i.clamp(1, last))
      [ pagy, WarDuelRows.new(page.to_a, viewer: current_player, our_ids: @board.ours.members.map { it.player.id }).rows ]
    end
end
