module DuelResultHelper
  TallyFigure = Data.define(:value, :sub, :score, :top)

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
