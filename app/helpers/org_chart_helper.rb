module OrgChartHelper
  UNPOSTED_SHOWN = 24
  RACE_LINES = { ineligible: :ineligible, vacant: :vacant }.freeze

  def org_player_name(player) = Accounts::PersonaName.clean(player.persona_name) || t("shell.player.fallback_name")

  def org_member_name(member)
    if member.me then t("grand_inventories.org_chart.you")
    elsif member.shown then org_player_name(member.player)
    else t("fortune_registers.show.hidden_player")
    end
  end

  def org_group_heading(service, group)
    post = profile_title_text(Game::WornTitle::Post.new(service, group.grade))
    group.members.many? ? t("grand_inventories.org_chart.group", post:, count: group.members.size) : post
  end

  def org_race_rank(race)
    rank = race.entries.find(&:me)&.rank if race.state == :running
    rank ? t("grand_inventories.org_chart.race.rank", count: rank) : t("grand_inventories.org_chart.race.no_rank")
  end

  def org_race_line(race)
    return t("grand_inventories.org_chart.race.#{RACE_LINES.fetch(race.state, :outside)}") unless race.state == :running

    if race.ahead_gap then org_race_gap(:ahead, race, race.ahead_gap)
    elsif race.behind_gap then org_race_gap(:behind, race, race.behind_gap)
    else t("grand_inventories.org_chart.race.alone")
    end
  end

  private

  def org_race_gap(key, race, gap)
    gap.zero? ? t("grand_inventories.org_chart.race.tied_#{key}") : t("grand_inventories.org_chart.race.#{key}", gap: race_amount(race.service, gap))
  end
end
