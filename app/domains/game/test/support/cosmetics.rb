# Card backs and avatars players own and wear.
module Cosmetics
  def active_card_back_of(player) = Game::PlayerState.where(player_id: player.id).pick(:active_card_back)
  def choose_avatar!(player, avatar) = Game::AvatarChoice.create!(player_id: player.id, event_id: SecureRandom.uuid, avatar:)
  def unlock_card_back!(player, back, at: Time.current) = Game::CardBackUnlock.record(player.id, back, at)
end
