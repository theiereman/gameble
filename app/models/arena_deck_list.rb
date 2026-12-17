# A player's season decks for the Duels screen and the challenge sheets.
class ArenaDeckList
  Row = Data.define(:token, :name, :count, :families, :usable) do
    def complete? = count == Game::SeasonDuels.deck_size

    def pickable? = usable

    def over_budget = false
  end

  def initialize(player)
    @player = player
  end

  def rows = @rows ||= decks.map { Row.new(token: it.token, name: it.name, count: it.count, families: it.families, usable: it.usable) }

  def count = rows.size

  def incomplete_count = rows.count { !it.complete? }

  def limit = Game::SeasonDecks.limit

  def room_left? = count < limit

  def chosen_token = (@chosen_token ||= [ Game::SeasonDecks.chosen_token(@player) ]).first

  private
    def decks = Game::SeasonDecks.listing(@player)
end
