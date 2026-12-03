class DuelChallengeSheet
  Pick = Data.define(:key, :title, :max)

  def initialize(player, decks: nil, locale: I18n.locale)
    @player = player
    @decks = decks
    @locale = locale
  end

  def friends = @friends ||= Game::FriendsOf.call(@player).select { Game::Visibility.open_to_friends?(it) }

  def online = @online ||= Game::ReachableFriends.call(@player)

  def reachable?(friend) = online.include?(friend)

  def head_to_head = @head_to_head ||= Game::DuelRecord.against(@player, friends)

  def seum = @seum ||= Game::SeumGauges.between(@player.id, friends.map(&:id))

  def decks = @decks.rows

  def deck_token = (@deck_token ||= [ Game::FrozenDeck.for(@player).value_or(nil)&.deck_token ]).first

  def ready? = deck_token.present?

  def own_picks(friend) = picks(own, cards(friend), free: true)

  def friend_picks(friend) = picks(Game::HeldCopies.call(friend), cards(friend), free: false)

  private

  def own = @own ||= Game::HeldCopies.call(@player)

  def cards(friend)
    @cards ||= {}
    @cards[friend.id] ||= Catalog::CardViews.call(own.keys + Game::HeldCopies.call(friend).keys, locale: @locale)
  end

  def picks(held, cards, free:)
    held.filter_map do |card_season_id, row|
      max = free ? row.free : row.quantity
      view = cards[card_season_id]
      Pick.new("#{view.id}--s#{view.season_number}", view.title, max) if view && max.positive?
    end
  end
end
