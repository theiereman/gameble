# What each ADVERSAIRES row of the war screen offers the viewer: the week's head-to-head and either DÉFIER or the reason there is none.
class WarChallenges
  def initialize(player, board, friends:, now: Time.current)
    @player = player
    @board = board
    @friends = friends
    @now = now
  end

  def head_to_head(opponent)
    record = records[opponent.id]
    record unless record.nil? || record == Game::DuelRecord::NONE || !shown?(opponent)
  end

  # :open, :sent or :busy; nil when the row offers nothing.
  def state(opponent)
    return unless open? && Game::ProfileAccess.open_to_friends?(opponent) && shown?(opponent)

    states.fetch(opponent.id, :open)
  end

  private

  def shown?(opponent) = Game::ProfileAccess.visible?(@player, opponent, friends: @friends)

  def open?
    return @open if defined?(@open)

    @open = !@board.settling? && Game::Squads::WarSeat.holds?(@player, now: @now)
  end

  def opponents = @opponents ||= @board.theirs.members.map(&:player)

  def records = @records ||= Game::Squads::WarHeadToHead.against(@player, @board.war, opponents)

  def states = @states ||= Game::Squads::WarChallengeStates.for(@player, @board.war, opponents, now: @now)
end
