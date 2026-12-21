require_relative "../../../accounts/test/support/player_records"

# The squads later tests reuse, written straight into the tables so the shared fixtures stay as they are:
# a public squad of four, a full squad, a private squad and a dissolved one, a private-profile player and a
# player who is banned. Members of the live squads claimed a daily bonus on this week's Monday, so they are active
# for a war paired that day, but the second of the private squad, whose last claim is old.
module SquadFixtures
  World = Struct.new(:public_squad, :full_squad, :private_squad, :dissolved_squad, :public_members, :full_members, :private_members, :former_leader,
    :private_profile, :banned, keyword_init: true)

  include PlayerRecords

  def build_squad_world
    public_members, full_members, private_members, former_leaders = [ 4, 5, 2, 1 ].each_with_index.map { |count, group| Array.new(count) { |index| squad_player(group, index) } }

    squads = {
      public_squad: found_squad("Les Veilleurs", public_members, "public"),
      full_squad: found_squad("Garde Pleine", full_members, "public"),
      private_squad: found_squad("Cercle Secret", private_members, "private"),
      dissolved_squad: found_squad("Ancienne Garde", [], "public", leader: former_leaders.first, dissolved_at: 2.days.ago)
    }
    claim_daily_bonus(public_members + full_members + private_members, inactive: private_members.last)

    World.new(**squads, public_members:, full_members:, private_members:, former_leader: former_leaders.first,
      private_profile: create_player(steam_id: next_squad_steam_id, visibility: :private), banned: accounts_players(:banned))
  end

  private

  def next_squad_steam_id
    @squad_steam_ids = (@squad_steam_ids || 0) + 1
    "7656119796050#{@squad_steam_ids.to_s.rjust(4, "0")}"
  end

  def squad_player(group, index) = create_player(steam_id: next_squad_steam_id, persona_name: "Squad #{group} member #{index + 1}")

  def found_squad(name, members, visibility, leader: members.first, dissolved_at: nil)
    squad = Game::Squad.create!(name:, name_key: Game::Squads::NameKey.of(name), visibility:, leader_id: leader.id, name_review: "clear", dissolved_at:,
      **Game::Squads::Crest.columns)
    members.each { Game::SquadMember.create!(squad:, player_id: it.id, joined_at: 8.days.ago) }
    squad
  end

  def claim_daily_bonus(players, inactive:)
    season_id = Catalog::PublishedSeason.call.id
    card_season_ids = [ catalog_card_seasons(:common_card_one).id ] * 3
    players.each do |player|
      day = player == inactive ? 40.days.ago.utc.to_date : Time.current.utc.beginning_of_week.to_date
      pack = Game::Pack.create!(**Game::Pack.row(player_id: player.id, kind: :bonus, season_id:, card_season_ids:, available_at: day.beginning_of_day))
      Game::DailyBonusClaim.create!(player_id: player.id, day:, pack_id: pack.id)
    end
  end
end
