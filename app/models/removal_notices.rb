# A removal's handlers end duels and pay their pot without publishing: the streams and push notices the inner events
# would have reached are reached here, from the rows those handlers left.
module RemovalNotices
  EVENTS = [ Accounts::PlayerBanned, Accounts::PlayerDeleted, Accounts::VisibilityChanged ].freeze

  def self.call(event)
    aftermath = Game::RemovalAftermath.call(event)
    return if aftermath.empty?

    PlayerStream.removed(aftermath)
    DuelStream.removed(aftermath)
    DuelPushNotice.removed(aftermath)
    LiveStream.removed(aftermath)
  end
end
