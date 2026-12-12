# Friendships, invitations and profile visits, written and read straight.
module Friendships
  def make_friends(one, two)
    low, high = [ one.id, two.id ].minmax
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
  end

  def friendship_count = Game::Friendship.count
  def delete_every_friendship! = Game::Friendship.delete_all
  def unfriend!(one, two) = Game::Friendship.where(low_player_id: [ one.id, two.id ].min, high_player_id: [ one.id, two.id ].max).delete_all
  def invitation_count = Game::Invitation.count
  def latest_invitation = Game::Invitation.last
  def sole_invitation = Game::Invitation.sole
  def profile_visit_count = Game::ProfileVisit.count
  def invite!(sender, recipient, **attributes) = Game::Invitation.create!(sender_id: sender.id, recipient_id: recipient.id, **attributes)
  def pending_invitation_from(sender) = Game::Invitation.pending.find_by!(sender_id: sender.id)

  def invitation_count_naming(player)
    Game::Invitation.where(sender_id: player.id).or(Game::Invitation.where(recipient_id: player.id)).count
  end

  def friendship_count_of(player) = Game::Friendship.of(player.id).count
end
