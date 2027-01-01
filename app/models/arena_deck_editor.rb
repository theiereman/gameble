# The season deck editor: the whole pool by family, the games the player owns ready to pick, the others shown locked.
class ArenaDeckEditor
  Item = Data.define(:index, :card_id, :slug, :appid, :title, :image_url, :family, :rarity, :cost, :attack, :defence, :power, :token, :printed, :owned, :picked)
  Group = Data.define(:family, :items) do
    def owned_count = items.count(&:owned)

    def special = items.select(&:power)

    def plain = items - special
  end

  attr_reader :deck

  def initialize(player, deck:, locale:, name: nil, picked: nil)
    @player = player
    @deck = deck
    @locale = locale
    @name = name
    @picked = picked
  end

  def name = @name || deck&.name.to_s

  def picked_ids = @picked_ids ||= (@picked || deck&.card_ids || []).to_set

  def size = Game::SeasonDuels.deck_size

  def most_legendaries = Game::SeasonDuels.most_legendaries

  def name_limit = Game::SeasonDecks::NAME_LIMIT

  def groups
    @groups ||= begin
      items = collection.map { item(it) }.sort_by { [ it.owned ? 0 : 1, -Game::SeasonDuels.rarities.index(it.rarity), it.cost, it.title.to_s ] }
      by_family = items.group_by(&:family)
      Game::SeasonDuels.families.map { Group.new(family: it, items: by_family.fetch(it, [])) }
    end
  end

  def slots_filled = Array.new(size) { it < picked_count }

  def pickable = items.select { it.owned || it.picked }

  def picked_count = items.count(&:picked)

  def card_ids_of(slugs)
    by_slug = faces.values.to_h { [ it.slug, it.card_id ] }
    slugs.filter_map { by_slug[it] }
  end

  private
    def items = groups.flat_map(&:items)

    def collection = @collection ||= Game::ArenaCollection.call(@player)

    def faces = @faces ||= Catalog::CardFaces.call(collection.map(&:card_id), locale: @locale)

    def item(entry)
      face = faces[entry.card_id]
      Item.new(index: nil, card_id: entry.card_id, slug: face&.slug, appid: entry.pool_card.appid, title: face&.title || entry.title, image_url: face&.image_url,
        family: entry.family, rarity: entry.rarity, cost: entry.cost, attack: entry.attack, defence: entry.defence, power: entry.power, token: nil, printed: face,
        owned: entry.owned, picked: picked_ids.include?(entry.card_id))
    end
end
