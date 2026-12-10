# Friendships written straight, without an invitation.
module Friendships
  def make_friends(one, two)
    low, high = [ one.id, two.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
  end
end
