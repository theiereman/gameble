module SeasonAllocationsHelper
  def allocation_achievement_name(achievement)
    t("achievements.names.#{achievement.key}")
  end

  def allocation_seat_holder(member)
    return t("season_allocations.show.committee.vacant") unless member.player

    Accounts::PersonaName.clean(member.player.persona_name) || t("feeds.show.nameless")
  end
end
