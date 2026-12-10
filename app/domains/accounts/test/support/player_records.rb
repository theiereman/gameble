# Players written straight, for the tests that need more than the fixtures' accounts.
module PlayerRecords
  def create_player(**attributes) = Accounts::Player.create!(**attributes)

  # A player with a Steam id of their own, told apart by `number`.
  def stranger(number) = create_player(steam_id: "7656119796031#{number.to_s.rjust(4, "0")}")

  def delete_players(ids) = Accounts::Player.where(id: ids).delete_all
end
