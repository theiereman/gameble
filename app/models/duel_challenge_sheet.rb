class DuelChallengeSheet
  def initialize(player, decks: nil, friends: nil)
    @player = player
    @decks = decks
    @friends = friends
  end

  def friends = @friends ||= Game::FriendsOf.call(@player).select { Game::Visibility.open_to_friends?(it) }

  def online = @online ||= Game::ReachableFriends.call(@player)

  def reachable?(friend) = online.include?(friend)

  def head_to_head = @head_to_head ||= Game::DuelRecord.against(@player, friends)

  def seum = @seum ||= Game::SeumGauges.between(@player.id, friends.map(&:id))

  def decks = @decks.rows

  def deck_token = (@deck_token ||= [ Game::FrozenDeck.for(@player).value_or(nil)&.deck_token ]).first

  def ready? = deck_token.present?
end
