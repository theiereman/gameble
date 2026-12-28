require "test_helper"

class BellHelperTest < ActionView::TestCase
  include DuelsHelper
  include FriendsHelper
  include ShellHelper
  include ProfileTitlesHelper
  include SquadsHelper

  setup { controller.request.path_parameters[:locale] = "en" }

  def hotwire_native_app? = false

  def text_of(sentence) = Nokogiri::HTML.fragment(sentence).text

  def subject_of(card: nil, partner_card: nil, set: nil)
    bell_reaction_subject(Game::BellItems::ReactionSubject.new(card:, partner_card:, set:))
  end

  def market_notice(kind: :outbid, other: accounts_players(:administrator), amount: 30_000, at: Time.utc(2026, 11, 10, 12, 0, 0))
    Game::Market::MarketNotices::Line.new(kind:, token: "tok", card: "Portal", other:, amount:, noticed_at: at)
  end

  test "a reaction line names the card, both cards of a trade, or the set the entry shows, in both languages" do
    assert_equal "Portal", subject_of(card: "Portal")
    assert_equal "Valve", subject_of(set: catalog_sets(:valve_one))
    assert_equal "Portal for Hades", subject_of(card: "Portal", partner_card: "Hades")
    I18n.with_locale(:fr) { assert_equal "Portal contre Hades", subject_of(card: "Portal", partner_card: "Hades") }
  end

  test "a reaction line whose card left the catalog names nothing" do
    assert_nil subject_of
  end

  test "an outbid line names the other player without a link, leads to the Annonce and clears with its target" do
    accounts_players(:administrator).update_columns(persona_name: "Max")

    line = bell_market_line(market_notice)

    assert_equal market_listing_path(token: "tok"), line.path
    assert_equal line.path, line.href
    assert_equal "market:tok:2026-11-10T12:00:00.000000Z", line.key
    assert_includes line.sentence, "Max"
    assert_includes line.sentence, "went past your maximum on Portal."
    assert_not_includes line.sentence, "<a"
    assert_not line.lasting
  end

  test "an outbid line reads in French" do
    accounts_players(:administrator).update_columns(persona_name: "Max")

    I18n.with_locale(:fr) { assert_includes bell_market_line(market_notice).sentence, "a dépassé votre maximum sur Portal." }
  end

  test "the outcome lines lead to the Annonce for a win and to MES VENTES for a sale or no offer, in both languages" do
    accounts_players(:administrator).update_columns(persona_name: "Max")
    won = bell_market_line(market_notice(kind: :won, other: nil, amount: 26_300))
    sold = bell_market_line(market_notice(kind: :sold, other: nil, amount: 23_670))
    unsold = bell_market_line(market_notice(kind: :unsold, other: nil, amount: nil))

    assert_equal [ market_listing_path(token: "tok"), market_my_sales_path, market_my_sales_path ], [ won, sold, unsold ].map(&:path)
    assert_includes won.sentence, "You won Portal for"
    assert_includes won.sentence, "26,300"
    assert_includes sold.sentence, "Portal sold. You receive"
    assert_includes unsold.sentence, "Portal received no offers. The card is returned to you."
    I18n.with_locale(:fr) do
      assert_includes bell_market_line(market_notice(kind: :won, other: nil)).sentence, "Vous avez remporté Portal pour"
      assert_includes bell_market_line(market_notice(kind: :sold, other: nil)).sentence, "Portal s'est vendue. Vous recevez"
      assert_includes bell_market_line(market_notice(kind: :unsold, other: nil)).sentence, "Portal n'a reçu aucune offre. La carte vous est rendue."
    end
  end

  test "a voided lead leads the seller to MES VENTES in both languages" do
    line = bell_market_line(market_notice(kind: :lead_voided, other: nil, amount: nil))

    assert_equal market_my_sales_path, line.path
    assert_includes line.sentence, "The leading player on Portal was removed. The auction restarts from its starting price."
    I18n.with_locale(:fr) do
      assert_includes bell_market_line(market_notice(kind: :lead_voided, other: nil, amount: nil)).sentence, "Le joueur en tête sur Portal a été retiré."
    end
  end

  def order_notice(kind:, amount: 1_300, at: Time.utc(2026, 11, 10, 12, 0, 0))
    edition = Catalog::CardViews.call([ catalog_card_seasons(:portal_one).id ], locale: :en).values.sole
    Game::Market::OrderNoticeLines::Line.new(kind:, token: "ord", listing_token: "lst", card: "Portal", edition:, other: nil, amount:, noticed_at: at)
  end

  test "a served order leads to the edition received, in both languages" do
    line = bell_order_line(order_notice(kind: :order_served))
    edition = order_notice(kind: :order_served).edition

    assert_equal [ card_season_path(slug: edition.id, number: edition.season_number), "order:ord:2026-11-10T12:00:00.000000Z" ], [ line.href, line.key ]
    assert_equal "Your order on Portal was filled: the card joins your collection.", text_of(line.sentence)
    I18n.with_locale(:fr) do
      assert_equal "Votre ordre sur Portal est servi\u202f: la carte rejoint votre collection.", text_of(bell_order_line(order_notice(kind: :order_served)).sentence)
    end
  end

  test "an expired order leads to My orders with the amount released, and a listing above it to the Annonce, without the seller" do
    expired = bell_order_line(order_notice(kind: :order_expired))
    above = bell_order_line(order_notice(kind: :listed_above_order))

    assert_equal [ market_my_orders_path, market_listing_path(token: "lst") ], [ expired.href, above.href ]
    assert_includes text_of(expired.sentence), "Your order on Portal expired. Your"
    assert_includes text_of(above.sentence), "Portal is on sale for"
    assert_includes text_of(above.sentence), ", above your order."
    I18n.with_locale(:fr) { assert_includes text_of(bell_order_line(order_notice(kind: :listed_above_order)).sentence), "Portal est en vente à" }
  end

  test "an order turned into a bid leads to its Annonce, leading or outbid, in both languages" do
    leads = bell_order_line(order_notice(kind: :order_leads))
    beaten = bell_order_line(order_notice(kind: :order_beaten))

    assert_equal [ market_listing_path(token: "lst") ] * 2, [ leads.href, beaten.href ]
    assert_includes text_of(leads.sentence), "Your order on Portal became a bid: it leads the auction up to"
    assert_includes text_of(beaten.sentence), "Your order on Portal became a bid and was outbid."
    I18n.with_locale(:fr) do
      assert_includes text_of(bell_order_line(order_notice(kind: :order_leads)).sentence), "Votre ordre sur Portal est devenu une enchère"
      assert_includes text_of(bell_order_line(order_notice(kind: :order_beaten)).sentence), "a été dépassé"
    end
  end

  def grouped(count:, seen: false) = Game::Market::GroupedWanted::Grouped.new(count:, card: "Portal", newest_at: Time.utc(2026, 11, 10, 12), seen:)

  test "the grouped wanted line counts the cards on sale, opens the wanted market and carries its seen state" do
    line = bell_wanted_line(grouped(count: 2))

    assert_equal [ "wanted:grouped:2026-11-10T12:00:00.000000Z", market_path(wanted: "1"), false ], [ line.key, line.href, line.read ]
    assert_equal "2 cards you are looking for are on sale.", line.sentence
    assert_equal "Portal, a card you want, is on sale.", bell_wanted_line(grouped(count: 1)).sentence
    assert bell_wanted_line(grouped(count: 2, seen: true)).read
    I18n.with_locale(:fr) do
      assert_equal "2 cartes que vous cherchez sont en vente.", bell_wanted_line(grouped(count: 2)).sentence
      assert_equal "Portal, une carte que vous voulez, est en vente.", bell_wanted_line(grouped(count: 1)).sentence
    end
  end

  test "a withdrawn listing tells its leader the amount is available again and leads to the Annonce" do
    line = bell_market_line(market_notice(kind: :withdrawn, other: nil))

    assert_equal market_listing_path(token: "tok"), line.path
    assert_includes line.sentence, "Portal was withdrawn from the market. Your"
    I18n.with_locale(:fr) { assert_includes bell_market_line(market_notice(kind: :withdrawn, other: nil)).sentence, "Portal a été retirée du marché. Vos" }
  end

  test "a kind the bell does not know is left out" do
    assert_nil bell_market_line(market_notice(kind: :unknown))
  end

  test "a removed player is named anonymously" do
    removed = accounts_players(:administrator)
    removed.update_columns(deleted_at: Time.current, steam_id: nil)

    assert_includes bell_market_line(market_notice(other: removed)).sentence, I18n.t("player_name.anonymous")
  end

  test "the market slot shows the listing lines, then the order lines, then the grouped wanted line, before the daily capsule" do
    items = Game::BellItems::Result.new(trades: [], updates: [], invitations: [], reactions: [], market: [ market_notice ],
      orders: [ order_notice(kind: :order_expired) ], wanted: grouped(count: 2), promotions: [], seat_losses: [], daily: nil, referrals: nil, duels: [], squads: [], messages: [],
      goal: Game::BellItems::GoalLine.new(week_start: Date.new(2026, 11, 9), reward_ready: false, target: 10, reached: false))

    assert_equal [ "market", "order", "wanted", "mission" ], bell_lines(items).map { it.key.split(":").first }
  end

  test "a message line leads to the trade, speaks both languages and keys on the newest unread message" do
    lea = accounts_players(:moderator)
    lea.update!(persona_name: "Léa")
    message = Game::BellItems::MessageLine.new(trade_token: "t" * 24, player: lea, newest_token: "m" * 24, count: 2)

    line = bell_message_line(message)

    assert_equal "Léa wrote to you on a trade.", line.sentence
    assert_equal trade_path(token: "t" * 24), line.href
    assert_equal "message:#{"t" * 24}:#{"m" * 24}", line.key
    assert_match Game::MarkBellRead::KEY_FORMAT, line.key
    I18n.with_locale(:fr) { assert_equal "Léa vous a écrit sur un échange.", bell_message_line(message).sentence }
  end

  test "a squad line leads to the squad, a name line to its settings, speaks both languages and carries a key the bell can mark read" do
    inviter = accounts_players(:moderator)
    inviter.update!(persona_name: "Thomas")
    invitation = Game::BellItems::SquadLine.new(kind: :invitation, token: "i" * 24, squad_token: "s" * 24, squad_name: "Les Pixels Errants", inviter:,
      noticed_at: Time.utc(2026, 12, 16, 9))
    removal = invitation.with(kind: :removed, inviter: nil)
    hidden = invitation.with(kind: :name_hidden, inviter: nil)
    pairing = invitation.with(kind: :war_started, inviter: nil)

    line = bell_squad_line(invitation)
    assert_equal "Thomas invites you to join Les Pixels Errants.", line.sentence
    assert_equal squad_path(token: "s" * 24), line.href
    assert_match Game::MarkBellRead::KEY_FORMAT, line.key
    assert_equal "You are no longer in Les Pixels Errants.", bell_squad_line(removal).sentence
    assert_equal "Management sets your squad against Les Pixels Errants this week.", bell_squad_line(pairing).sentence
    I18n.with_locale(:fr) do
      assert_equal "La Direction oppose votre escouade à Les Pixels Errants cette semaine.", bell_squad_line(pairing).sentence
      assert_equal "Thomas vous invite dans l'escouade Les Pixels Errants.", bell_squad_line(invitation).sentence
      assert_equal "Le nom de votre escouade est masqué en attendant une vérification.", bell_squad_line(hidden).sentence
    end
    assert_equal squad_settings_path(token: "s" * 24), bell_squad_line(hidden).href
    assert_equal squad_settings_path(token: "s" * 24), bell_squad_line(hidden.with(kind: :name_refused)).href
  end

  test "a war result line leads to the record and says who won, by what score and what decided it, with the capsule for a winner" do
    result = Game::BellItems::WarResult.new(won: true, ours: 2, theirs: 1, by_share: false, decided_by: "fronts", capsule: true)
    won = Game::BellItems::SquadLine.new(kind: :war_result, token: "w" * 24, squad_token: "s" * 24, squad_name: "Cellule Bêta-Test", inviter: nil, noticed_at: Time.utc(2026, 12, 21), result:)
    tied = won.with(result: result.with(won: false, ours: 1, theirs: 1, decided_by: "capsules", capsule: false))

    assert_equal squad_record_path(token: "s" * 24), bell_squad_line(won).href
    assert_equal "Victory against Cellule Bêta-Test, 2 fronts to 1. Merit always pays off in the end. A war capsule joins your reserve.", bell_squad_line(won).sentence
    assert_equal "War lost against Cellule Bêta-Test, 1 front to 1, decided by capsules.", bell_squad_line(tied).sentence
    assert_equal "War lost against Cellule Bêta-Test, 1 front to 1, decided on sales revenue.", bell_squad_line(tied.with(result: tied.result.with(decided_by: "sales"))).sentence
    averaged = won.with(result: result.with(ours: 57, theirs: 43, by_share: true, decided_by: "average", capsule: false))
    assert_match "Victory against Cellule Bêta-Test, 57% to 43%.", bell_squad_line(averaged).sentence
    I18n.with_locale(:fr) do
      assert_equal "Victoire contre Cellule Bêta-Test, 2 fronts à 1. Le mérite finit toujours par payer. Une capsule de guerre rejoint votre réserve.", bell_squad_line(won).sentence
      assert_equal "Victoire contre Cellule Bêta-Test, 1 front à 1, départagée aux capsules. Le mérite finit toujours par payer.", bell_squad_line(tied.with(result: tied.result.with(won: true))).sentence
      assert_equal "Guerre perdue contre Cellule Bêta-Test, 1 front à 1, départagée aux capsules.", bell_squad_line(tied).sentence
      assert_equal "Guerre perdue contre Cellule Bêta-Test, 1 front à 1, départagée au chiffre d'affaires.", bell_squad_line(tied.with(result: tied.result.with(decided_by: "sales"))).sentence
      assert_equal "Guerre perdue contre Cellule Bêta-Test, 0 front à 3.", bell_squad_line(tied.with(result: tied.result.with(ours: 0, theirs: 3, decided_by: "fronts"))).sentence
    end
  end

  TOKEN = "a" * 24

  def duel_line(kind:, outcome: nil, score: 0, other_score: 0)
    Game::BellItems::DuelLine.new(token: TOKEN, opponent: accounts_players(:moderator), kind:, outcome:, score:, other_score:, ended_at: nil, noticed_at: nil)
  end

  test "a duel in progress is a lasting resume line to the duel, in both languages" do
    accounts_players(:moderator).update_columns(persona_name: "Hugo")
    line = bell_duel_line(duel_line(kind: :resume))

    assert_equal [ "duel-resume:#{TOKEN}", "/en/duels/#{TOKEN}", true ], [ line.key, line.href, line.lasting ]
    assert_equal [ "Your duel against Hugo awaits your return.", "Resume" ], [ line.sentence, line.action ]
    I18n.with_locale(:fr) do
      assert_equal [ "Votre duel contre Hugo attend votre retour.", "Reprendre" ], [ bell_duel_line(duel_line(kind: :resume)).sentence, bell_duel_line(duel_line(kind: :resume)).action ]
    end
  end

  test "a finished shooting duel names the outcome and no score, in both languages" do
    accounts_players(:moderator).update_columns(persona_name: "Hugo")
    line = duel_line(kind: :finished, outcome: :win, score: nil, other_score: nil)

    assert_equal "Duel against Hugo finished: victory.", bell_duel_line(line).sentence
    I18n.with_locale(:fr) { assert_equal "Duel contre Hugo terminé\u202f: victoire.", bell_duel_line(line).sentence }
  end

  test "a finished duel is a result line with the player's score first, in both languages" do
    accounts_players(:moderator).update_columns(persona_name: "Hugo")
    win = bell_duel_line(duel_line(kind: :finished, outcome: :win, score: 6, other_score: 4))

    assert_equal [ "duel:#{TOKEN}", false, nil ], [ win.key, win.lasting, win.action ]
    assert_equal "Duel against Hugo finished: victory, 6 to 4.", win.sentence
    I18n.with_locale(:fr) do
      assert_equal "Duel contre Hugo terminé\u202f: défaite, 3 à 7.", bell_duel_line(duel_line(kind: :finished, outcome: :loss, score: 3, other_score: 7)).sentence
      assert_equal "Duel contre Hugo terminé\u202f: égalité, 5 à 5.", bell_duel_line(duel_line(kind: :finished, outcome: :draw, score: 5, other_score: 5)).sentence
    end
  end

  test "each type of line carries the drawing of what it is about" do
    player = accounts_players(:administrator)
    at = Time.utc(2026, 11, 10, 12)
    token = "A" * 24
    bell = Game::BellItems
    squad = { token:, squad_token: token, squad_name: "Vanguard", inviter: nil, noticed_at: at }
    war = bell::WarResult.new(won: true, ours: 3, theirs: 1, by_share: false, decided_by: "fronts", capsule: false)

    {
      "trade" => [
        bell_trade_line(bell::TradeLine.new(token:, player:, revision: 1)),
        bell_trade_update_line(bell::UpdateLine.new(token:, player:, outcome: "accepted", closed_at: at))
      ],
      "add-friend" => [ bell_invitation_line(bell::InvitationLine.new(token:, player:)) ],
      "heart" => [ bell_reaction_line(bell::ReactionLine.new(token:, name: "Max", others: 0, count: 1, noticed_at: at, kinds: {}, subject: bell::ReactionSubject.new(card: "Portal", partner_card: nil, set: nil))) ],
      "duel" => %i[resume finished lapsed].map do |kind|
        bell_duel_line(bell::DuelLine.new(token:, opponent: player, kind:, outcome: :win, score: 2, other_score: 1, ended_at: at, noticed_at: at))
      end,
      "sell" => [ bell_market_line(market_notice) ],
      "order" => [ bell_order_line(order_notice(kind: :order_served)) ],
      "wanted" => [ bell_wanted_line(grouped(count: 2)) ],
      "grade" => [
        bell_promotion_line(bell::PromotionLine.new(service: "archives", grade: 2, player_token: token)),
        bell_seat_loss_line(bell::SeatLossLine.new(season_number: 1, player_token: token))
      ],
      "squad" => [ bell_squad_line(bell::SquadLine.new(kind: :name_hidden, **squad)), bell_squad_line(bell::SquadLine.new(kind: :war_result, result: war, **squad)) ],
      "message" => [ bell_message_line(bell::MessageLine.new(trade_token: token, player:, newest_token: "new", count: 1)) ],
      "capsule" => [ bell_referral_line(bell::ReferralLine.new(count: 2, newcomer: nil, earned_at: at)), bell_daily_line(at.to_date) ],
      "goal" => [ true, false ].map { |reward_ready| bell_goal_line(bell::GoalLine.new(week_start: at.to_date, reward_ready:, target: 1_500, reached: true)) }
    }.each do |icon, lines|
      assert_equal [ icon ], lines.map(&:icon).uniq
      assert_includes action_icon(icon), "<svg"
    end
  end
end
