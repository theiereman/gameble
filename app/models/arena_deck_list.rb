# A player's season decks for the Duels screen and the challenge sheets.
class ArenaDeckList
  Row = Data.define(:token, :name, :count, :families, :usable, :card_ids) do
    def complete? = count == Game::SeasonDuels.deck_size

    def pickable? = usable

    def over_budget = false
  end

  def initialize(player, locale:)
    @player = player
    @locale = locale
  end

  def rows
    @rows ||= decks.map do |deck|
      Row.new(token: deck.token, name: deck.name, count: deck.count, families: deck.families, usable: deck.usable, card_ids: deck.card_ids)
    end
  end

  def loadouts
    @loadouts ||= default_decks.map do |deck|
      Row.new(token: deck.token, name: I18n.t("duels.loadouts.#{deck.key}", locale: @locale), count: deck.card_ids.size, families: deck.families,
        usable: true, card_ids: deck.card_ids)
    end
  end

  def choices = rows + loadouts

  def covers(row) = row.card_ids.map { faces[it]&.image_url } + [ nil ] * (Game::SeasonDuels.deck_size - row.count)

  def count = rows.size

  def first_incomplete = rows.find { !it.complete? }

  def limit = Game::SeasonDecks.limit

  def room_left? = count < limit

  def chosen_token = (@chosen_token ||= [ Game::SeasonDecks.chosen_token(@player) ]).first

  private
    def decks = @decks ||= Game::SeasonDecks.listing(@player)

    def default_decks = @default_decks ||= Game::SeasonDecks.loadouts

    def faces = @faces ||= Catalog::CardFaces.call((decks + default_decks).flat_map(&:card_ids), locale: @locale)
end
