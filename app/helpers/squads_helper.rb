module SquadsHelper
  INVITE_SHEET_ID = "squad-invite-sheet".freeze

  def squad_name(squad) = Game::Squads::DisplayName.for(squad, current_player)

  def squad_name_notice(squad)
    return unless current_player&.id == squad.leader_id && Game::Squads::DisplayName.refused?(squad)

    squad.name_review == "confirmed" ? t("squads.name_notice.refused") : t("squads.name_notice.hidden")
  end

  def squad_wins(squad) = squad_wins_count(Game::Squads::WarWins.of(squad))

  def squad_wins_count(count) = t("squads.wins", count:)

  def squad_members_count(count) = t("squads.members_count", count:, max: Game::SquadMembership::SEATS)

  def squad_week_label(time)
    day = time.to_date
    l(day, format: day.day == 1 ? :day_month_first : :day_month)
  end

  def squad_war_tiebreak(row) = (t("wars.show.tiebreak.#{row.tiebreak}") if row.tiebreak)

  def squad_war_figure(score, by_share:) = by_share ? number_to_percentage(score, precision: 0) : score.to_s

  def squad_war_score(ours, theirs, by_share:)
    return t("wars.fronts_to", count: ours, theirs:) unless by_share

    t("wars.share_to", ours: squad_war_figure(ours, by_share:), theirs: squad_war_figure(theirs, by_share:))
  end

  def squad_war_spoken(row)
    opponent = squad_name(row.opponent)
    score = squad_war_score(row.ours, row.theirs, by_share: row.by_share?)
    result = t(row.won? ? "squads.record.won" : "squads.record.lost")
    week = squad_week_label(row.starts_at)
    return t("squads.record.spoken", result:, squad: opponent, score:, week:) unless row.tiebreak

    t("squads.record.spoken_tiebreak", result:, squad: opponent, score:, week:, tiebreak: t("wars.decided.#{row.tiebreak}"))
  end

  def squad_name_limit = Game::Squads::NameRules::LENGTH.max

  def squad_dialog_id(kind, token = nil) = [ "squad", kind, token ].compact.join("-")

  def squad_invite_row_id(token) = "squad-invite-#{token}"

  def squad_member_dialog_id(token) = squad_dialog_id("member", token)

  def squad_member_frame_id(token) = squad_dialog_id("member-profile", token)

  def squad_member_actions_menu_id(token) = squad_dialog_id("member-actions", token)

  def squad_member_report_dialog_id(token) = squad_dialog_id("member-report", token)

  def squad_member_link(squad, player, &)
    opener = dialog_opener_attributes(squad_member_dialog_id(player.token), label: nil)
    link_to squad_member_path(token: squad.token, member_token: player.token), class: "war-roster__opener",
      aria: opener[:aria], data: opener[:data].merge(turbo_prefetch: false), &
  end

  def crested_name(name_tag, crest, size: 16)
    tag.span(safe_join([ render(CrestComponent.new(squad: crest, size:)), name_tag ]), class: "player-name-crested")
  end

  def squad_crest_of(player)
    @squad_crests ||= {}
    return @squad_crests[player.id] if @squad_crests.key?(player.id)

    @squad_crests[player.id] = Game::Squads::CrestsOf.for([ player ], viewer: current_player)[player.id]
  end

  def squad_row_of(player)
    crest = squad_crest_of(player)
    squad = crest && Game::Squads::SquadByToken.call(crest.token)
    squad && Game::Squads::SquadsToJoin.of(squad, current_player)
  end

  def squad_row_facts(row, friends: true)
    names = friends ? row.friends.map { friend_name(it) } : []
    facts = names.any? ? [ t("squads.to_join.friends", count: names.size, names: names.join(", ")) ] : []
    facts << squad_members_count(row.members)
    facts << squad_wins_count(row.wins) if names.empty?
    safe_join(facts, " · ")
  end
end
