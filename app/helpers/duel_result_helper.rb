module DuelResultHelper
  TallyFigure = Data.define(:value, :sub, :score, :top)

  def duel_opponent_name(result) = result.bot? ? t("duels.shooting.bot") : duel_plain_name(result.opponent)

  def duel_ending_line(result)
    key = result.ending == :absence ? "absence_#{result.outcome}" : result.ending
    t("duels.shooting.ending.#{key}")
  end

  def duel_entry_line(entry, name)
    shooter = entry.mine ? t("duels.shooting.you") : name
    return t("duels.shooting.journal.pass", name: shooter) if entry.pass

    t("duels.shooting.journal.shot", name: shooter, card: duel_face_title(entry.card), target: duel_target_title(entry),
      percent: entry.chance_percent, outcome: duel_shot_outcome(entry))
  end

  def duel_shot_outcome(entry)
    return t("duels.shooting.outcome.hit_destroyed") if entry.hit && entry.damage.zero?
    return t("duels.shooting.outcome.hit", damage: entry.damage) if entry.hit
    return t("duels.shooting.outcome.miss_riposte", riposte: entry.riposte) if entry.riposte.positive?

    t("duels.shooting.outcome.miss")
  end

  def duel_target_title(entry) = entry.target ? duel_face_title(entry.target) : t("duels.shooting.exposed_target")

  def duel_log_card(face, stamp: nil)
    face_art = face.card ? render(CardComponent.new(card: face.card, size: :grid, tilt: false, duel: true, in_play: false)) : tag.span(duel_face_title(face), class: "duel-log__blank")
    tag.span(class: "duel-log__card", data: { out: stamp.present? }) { safe_join([ face_art, duel_log_stamp(stamp) ].compact) }
  end

  def duel_log_stamp(stamp)
    tag.span(t("duels.shooting.figure.#{stamp}_word"), class: "duel-log__stamp", data: { stamp: }) if stamp
  end

  def duel_shot_loss(entry) = entry.hit ? entry.damage : entry.riposte

  def duel_shot_loser(entry) = entry.hit == entry.mine ? :theirs : :mine

  def duel_shot_drop?(entry, side) = duel_shot_loser(entry) == side && duel_shot_loss(entry).positive?

  def duel_result_loss(entry, name)
    amount = duel_shot_loss(entry)
    loser = duel_shot_loser(entry)
    who = loser == :mine ? t("duels.shooting.you") : name
    line = amount.positive? ? t("duels.shooting.figure.loss", name: who, amount:) : t("duels.shooting.figure.no_loss", name: who)
    tag.span(class: "duel-plate__loss duel-fil__loss", data: { owner: loser, zero: amount.zero? }) { safe_join([ tag.i(class: "duel-plate__swatch"), line ]) }
  end

  def duel_shot_spoken(entry, name)
    lives = t("duels.shooting.result.lives_after", mine: [ entry.mine_life, 0 ].max, name:, theirs: [ entry.theirs_life, 0 ].max)
    "#{duel_entry_line(entry, name)}. #{lives}"
  end

  def duel_chart_spoken(board, name)
    chart = board.life_chart
    t("duels.shooting.result.chart_spoken", name:, mine_start: chart.start(:mine), mine_end: [ board.mine.life, 0 ].max,
      theirs_start: chart.start(:theirs), theirs_end: [ board.theirs.life, 0 ].max)
  end

  def duel_tally_figures(board)
    sides = { mine: board.tally(mine: true), theirs: board.tally(mine: false) }
    damage_top = [ *sides.values.map(&:damage_dealt), 1 ].max
    {
      hits: sides.transform_values { TallyFigure.new(value: t("duels.shooting.result.tally.hits_value", hits: it.hits, shots: it.shots),
        sub: t("duels.shooting.result.tally.hits_share", percent: it.accuracy_percent), score: it.accuracy_percent, top: 100) },
      average_chance: sides.transform_values { TallyFigure.new(value: t("duels.shooting.figure.chance", percent: it.average_chance_percent),
        sub: t("duels.shooting.result.tally.per_shot"), score: it.average_chance_percent, top: 100) },
      damage: sides.transform_values { TallyFigure.new(value: it.damage_dealt.to_s,
        sub: t("duels.shooting.result.tally.riposte", count: it.riposte_dealt), score: it.damage_dealt, top: damage_top) }
    }
  end
end
