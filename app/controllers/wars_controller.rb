class WarsController < ApplicationController
  def show
    authorize :war, :show?

    squad = Game::SquadMembership.squad_of(current_player)
    return redirect_to squads_path unless squad

    @board = Game::Squads::WarBoard.for(squad)
    return redirect_to squad_path(token: squad.token) unless @board

    @connected = Game::Connections.among(current_player, @board.ours.members.map { it.player.id } + @board.theirs.members.map { it.player.id })
    @challenges = WarChallenges.new(current_player, @board, friends: @connected)
  end
end
