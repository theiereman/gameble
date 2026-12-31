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

  def picked_friend
    return @picked_friend if defined?(@picked_friend)

    @picked_friend = @picked && (friends.find { it.token == @picked } || opposing_member)
  end

  # Opened from the war screen on a player who is no friend: the sheet is named after them.
  def opponent? = picked_friend.present? && friends.exclude?(picked_friend)

  def war
    return @war if defined?(@war)

    @war = (Game::Squads::WarBetween.for(@player, picked_friend) if picked_friend)
  end

  # The modes in which a duel challenged now could end after the war does, "live" or the days per turn.
  def too_late_for
    return [] unless war

    [ ("live" if too_late?(live: true, days: nil)), *Game::LanesRules.deferred_turn_days.select { too_late?(live: false, days: it) }.map(&:to_s) ].compact
  end

  def reachable?(friend) = online.include?(friend)

  def head_to_head = @head_to_head ||= Game::DuelRecord.against(@player, [ *friends, *picked_friend ].uniq)

  def decks = @decks.choices

  def deck_token
    return @decks.chosen_token if @decks.is_a?(ArenaDeckList)

    (@deck_token ||= [ Game::FrozenDeck.for(@player).value_or(nil)&.deck_token ]).first
  end

  def ready? = decks.any?(&:complete?)

  private

  def too_late?(live:, days:, now: Time.current)
    Game::Squads::WarDuelTiming.too_late?(war, live:, days: days || 1, challenged_at: now, now:)
  end

  def opposing_member
    other = Accounts::PlayerByToken.call(@picked)
    other if other && Game::DuelEligibility.allowed?(@player, other) && Game::ProfileAccess.open_to_friends?(other) && Game::ProfileAccess.visible?(@player, other)
  end
end
