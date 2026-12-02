class DuelChallengeSheet
  def initialize(player)
    @player = player
  end

  def friends = @friends ||= Game::ReachableFriends.call(@player)
end
