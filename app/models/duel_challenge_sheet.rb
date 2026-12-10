class DuelChallengeSheet
  def initialize(player, decks: nil, friends: nil, picked: nil, days: nil)
    @player = player
    @decks = decks
    @friends = friends
    @picked = picked
    @days = days
  end

  def friends = @friends ||= Game::FriendsOf.call(@player).select { Game::ProfileAccess.open_to_friends?(it) }

  def online = @online ||= Game::ReachableFriends.call(@player)

  # The days per turn a rematch asks for, which opens the sheet on a deferred duel.
  def days = (@days.to_i if @days.present?)

  def picked_friend = @picked && friends.find { it.token == @picked }

  def reachable?(friend) = online.include?(friend)

  def head_to_head = @head_to_head ||= Game::DuelRecord.against(@player, friends)

  def seum = @seum ||= Game::SeumGauges.between(@player.id, friends.map(&:id))

  def decks = @decks.rows

  def deck_token = (@deck_token ||= [ Game::FrozenDeck.for(@player).value_or(nil)&.deck_token ]).first

  def ready? = decks.any?(&:complete?)
end
