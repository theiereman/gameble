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

  def duel_card_actions = "click->duel-card#click pointerdown->duel-card#down pointermove->duel-card#move pointerup->duel-card#up pointercancel->duel-card#abort"

  def duel_shot_outcome(entry)
    return t("duels.shooting.outcome.hit_destroyed") if entry.hit && entry.damage.zero?
    return t("duels.shooting.outcome.hit", damage: entry.damage) if entry.hit
    return t("duels.shooting.outcome.miss_riposte", riposte: entry.riposte) if entry.riposte.positive?

    t("duels.shooting.outcome.miss")
  end

  def duel_entry_line(entry, name)
    shooter = entry.mine ? t("duels.shooting.you") : name
    return t("duels.shooting.journal.pass", name: shooter) if entry.pass

    t("duels.shooting.journal.shot", name: shooter, card: duel_face_title(entry.card), target: duel_target_title(entry),
      percent: entry.chance_percent, outcome: duel_shot_outcome(entry))
  end

  def duel_log_card(face, stamp: nil)
    face_art = face.card ? render(CardComponent.new(card: face.card, size: :grid, tilt: false, duel: true)) : tag.span(duel_face_title(face), class: "duel-log__blank")
    tag.span(class: "duel-log__card", data: { out: stamp.present? }) { safe_join([ face_art, duel_log_stamp(stamp) ].compact) }
  end

  def duel_log_life(stamp: nil)
    tag.span(class: "duel-log__card duel-log__card--life") do
      safe_join([ tag.span(t("duels.shooting.journal.exposed_short"), class: "duel-log__blank"), duel_log_stamp(stamp) ].compact)
    end
  end

  def duel_log_stamp(stamp)
    tag.span(t("duels.shooting.figure.#{stamp}_word"), class: "duel-log__stamp", data: { stamp: }) if stamp
  end

  def duel_log_loss(entry)
    amount = entry.hit ? entry.damage : entry.riposte
    owner = entry.hit == entry.mine ? "theirs" : "mine"
    tag.span(class: "duel-plate__loss duel-log__loss", data: { owner:, zero: amount.zero? }) { safe_join([ tag.i(class: "duel-plate__swatch"), "−#{amount}" ]) }
  end

  def duel_banner(board)
    name = duel_opponent_name(board)
    return duel_ending_line(board) if board.over?
    turn = duel_turn_line(board, name)
    board.last_entry ? "#{duel_last_line(board, name)} · #{turn}" : turn
  end

  def duel_turn_line(board, name) = board.my_turn? ? t("duels.shooting.banner.your_turn") : t("duels.shooting.banner.their_turn", name:)

  def duel_simple_line(entry, name)
    t("duels.shooting.context.#{duel_entry_side(entry)}.#{duel_entry_kind(entry)}", name:, amount: entry.hit ? entry.damage : entry.riposte)
  end

  def duel_impact_line(entry, name) = t("duels.shooting.context.#{duel_entry_side(entry)}.impact", name:, amount: entry.damage)

  def duel_entry_side(entry) = entry.mine ? :mine : :theirs

  def duel_entry_kind(entry)
    return :passed if entry.pass
    return entry.damage.positive? ? :hit : :destroyed if entry.hit

    entry.riposte.positive? ? :riposte : :missed
  end

  def duel_target_title(entry) = entry.target ? duel_face_title(entry.target) : t("duels.shooting.exposed_target")

  def duel_ending_line(board)
    key = board.ending == :absence ? "absence_#{board.outcome}" : board.ending
    t("duels.shooting.ending.#{key}")
  end

  def duel_last_line(board, name)
    entry = board.last_entry
    return duel_entry_line(entry, name) unless entry.pass

    side = entry.mine ? board.mine : board.theirs
    t("duels.shooting.turn_passed", count: side.passes, max: Game::DuelRules.shooting::MAX_PASSES)
  end

  def duel_plate_row(kind, word, name, owner, amount)
    loss = amount.positive? ? t("duels.shooting.figure.loss", name:, amount:) : t("duels.shooting.figure.no_loss", name:)
    tag.span(class: [ kind, "duel-plate__row" ]) do
      safe_join([ tag.span(word, class: "duel-plate__word"), " ",
        tag.span(class: "duel-plate__loss", data: { owner:, zero: amount.zero? }) { safe_join([ tag.i(class: "duel-plate__swatch"), loss ]) } ])
    end
  end

  def duel_turn(board)
    return "none" if board.over?

    board.my_turn? ? "mine" : "theirs"
  end

  def duel_clock_seconds(seconds) = t("duels.shooting.clock.seconds", seconds:)

  def duel_zero_name(board, name) = board.outcome == :win ? name : t("duels.shooting.you")


  def duel_opponent_name(board) = board.bot? ? t("duels.shooting.bot") : duel_plain_name(board.opponent)
end
