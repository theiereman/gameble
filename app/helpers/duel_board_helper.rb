module DuelBoardHelper
  def duel_face_title(face) = face.card&.title.to_s

  def duel_face_label(face, side)
    t("duels.shooting.face_label", title: duel_face_title(face), attack: face.attack, defence: face.defence, side: t("duels.shooting.sides.#{side}"))
  end

  def duel_badges(figures)
    figures.badges.filter_map { t("duels.shooting.badges.#{it}", default: nil) }.map { " · #{it}" }.join
  end

  def duel_figures_line(title, figures)
    return t("duels.shooting.figures_exposed", title:, damage: figures.damage) + duel_badges(figures) if figures.badges.include?(:exposed)

    t("duels.shooting.figures", title:, percent: figures.chance_percent, damage: figures.damage, riposte: figures.riposte) + duel_badges(figures)
  end

  def duel_figures_short(figures)
    return t("duels.shooting.figures_short_exposed", damage: figures.damage) + duel_badges(figures) if figures.badges.include?(:exposed)

    t("duels.shooting.figures_short", percent: figures.chance_percent, damage: figures.damage, riposte: figures.riposte) + duel_badges(figures)
  end

  def duel_shot_outcome(entry)
    return t("duels.shooting.outcome.hit_destroyed") if entry.hit && entry.damage.zero?
    return t("duels.shooting.outcome.hit", damage: entry.damage) if entry.hit
    return t("duels.shooting.outcome.miss_riposte", riposte: entry.riposte) if entry.riposte.positive?

    t("duels.shooting.outcome.miss")
  end

  def duel_entry_line(entry, name)
    shooter = entry.mine ? t("duels.shooting.you") : name
    return t("duels.shooting.journal.pass", name: shooter) if entry.pass

    t("duels.shooting.journal.shot", name: shooter, card: duel_face_title(entry.card), target: entry.target ? duel_face_title(entry.target) : t("duels.shooting.exposed_target"),
      percent: entry.chance_percent, outcome: duel_shot_outcome(entry))
  end

  def duel_banner(board)
    name = duel_opponent_name(board)
    return t("duels.shooting.ending.#{board.ending}") if board.over?
    turn = board.my_turn? ? t("duels.shooting.banner.your_turn") : t("duels.shooting.banner.their_turn", name:)
    board.last_entry ? "#{duel_entry_line(board.last_entry, name)} · #{turn}" : turn
  end

  def duel_opponent_name(board) = board.bot? ? t("duels.shooting.bot") : duel_plain_name(board.opponent)

  def duel_life_percent(side) = (100.0 * side.life / side.max_life).round
end
