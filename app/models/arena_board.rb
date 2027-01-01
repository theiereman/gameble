# What the board of a season duel shows one seat, with both players' names, avatars and card backs. The view keeps the
# other side's hand and both draw orders to itself.
class ArenaBoard
  MINUS = "−"
  Player = Data.define(:player, :avatar, :back)

  delegate :token, :stream_key, :move_number, :turn, :energy, :goal, :mine, :theirs, :committed, :other_ready, :last_turn, :practice,
    :deadline, :ending, :outcome, :lead, :finished?, :accepting_cards?, :ready, :capsule, :rating_change, :guided, :guide, to: :view

  attr_reader :view

  def initialize(duel, seat, locale:)
    @duel = duel
    @seat = seat
    @view = Game::ArenaSeat.call(duel, seat, locale:)
  end

  def opponent_player
    return @opponent_player if defined?(@opponent_player)

    other = @duel.seats.find { it.role != @seat.role }
    @opponent_player = other&.player_id && Accounts::PlayerById.call(other.player_id)
  end

  def me = @me ||= Accounts::PlayerById.call(@seat.player_id)

  def players = @players ||= { mine: dressed(me), theirs: dressed(opponent_player) }

  def rating(side)
    player = players.fetch(side).player
    Game::SeasonRanking.of(player).rating if player
  end

  RESULT_LOOKS = { won: "win", lost: "loss", draw: "draw" }.freeze

  def result_look = RESULT_LOOKS.fetch(outcome)

  def signed(amount)
    return "0" if amount.zero?

    amount.positive? ? "+#{amount}" : "#{MINUS}#{amount.abs}"
  end

  def spent = committed.sum { it.face.cost }

  def committed_at(slot) = committed.find { it.slot == slot }

  def hand_left = mine.hand.reject { |face| committed.any? { it.face.index == face.index } }

  def most_placements = Game::SeasonDuels.slots

  def events_at(side, slot) = last_turn ? last_turn.events.select { it.side == side && it.slot == slot } : []

  def arrived?(side, slot) = last_turn ? last_turn.arrivals.any? { it.side == side && it.slot == slot } : false

  def fallen_at(side, slot) = events_at(side, slot).reverse.find { it.kind == :out && it.face }&.face

  def strikes_twice?(side, slot)
    face = slot.face || fallen_at(side, slot.number)
    face.present? && Game::SeasonDuels.strikes_twice?(face.power)
  end

  # The card an edge one struck hit it back: the only hit an edge card takes from a card in play.
  def ripostes?(side, slot)
    return false unless last_turn

    last_turn.events.any? { it.kind == :hit && it.side != side && it.by == slot && edge?(it.slot) && it.amount.to_i.positive? }
  end

  def stand_at(side, slot)
    stand = last_turn&.stands&.dig(side, slot.number)
    return unless stand

    face = slot.face || fallen_at(side, slot.number)
    { **stand.to_h, base: face.attack, base_defence: face.defence, shifts: stand.shifts.map(&:to_h), end: (slot.to_h.slice(:attack, :defence, :full) if slot.face) }
  end

  # Neither side had a card left: the score already counts the turns that were still to come.
  def played_out?
    return false unless %i[points spent].include?(ending) && last_turn&.struck == mine.slots.size && last_turn.number < Game::SeasonDuels.turn_limit

    sides = [ mine, theirs ]
    sides.all? { it.hand_count.zero? && it.deck_count.zero? } && sides.any? { |side| side.slots.any?(&:face) }
  end

  def last_turn_number = last_turn&.number

  def opening_hand? = last_turn.nil? && !finished?

  def opening?(slot) = last_turn.present? && !finished? && slot.open && slot.face.nil? && slot.opens_on == turn

  private

  def edge?(number) = mine.slots[number].edge

  def dressed(player)
    return Player.new(player: nil, avatar: Game::AvatarCatalog.default, back: Game::CardBackCatalog.find(Game::CardBackCatalog::STANDARD)) unless player

    Player.new(player:, avatar: Game::ActiveAvatar.call(player),
      back: Game::CardBackCatalog.find(Game::CardBackCatalog.active_key(player)))
  end
end
