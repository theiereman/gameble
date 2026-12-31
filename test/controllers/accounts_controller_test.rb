require "test_helper"
require_relative "../support/game_packs"
require_relative "../support/steam_sign_in"
require_relative "../support/custom_sets"

class AccountsControllerTest < ActionDispatch::IntegrationTest
  include GamePacks
  include SteamSignIn

  setup do
    @player = accounts_players(:player)
  end

  test "a player banned while signed in cannot delete their own account" do
    sign_in(@player)
    @player.update!(banned_at: Time.current)

    delete account_path(locale: :en), params: { confirmation: "DELETE" }

    assert_not_predicate @player.reload, :deleted?
    assert_not_nil @player.steam_id
  end

  ERASED_OR_CANCELLED = {
    "accounts_players" => { fr: [ "votre identifiant Steam", "votre nom", "votre profil et son lien", "l'heure de votre dernière visite", "votre dernier export de données", "votre thème de menu actif" ],
                            en: [ "your Steam id", "your name", "your profile and its link", "the time of your last visit", "your last data export", "your active menu theme" ] },
    "accounts_data_exports" => { fr: [ "votre dernier export de données" ], en: [ "your last data export" ] },
    "accounts_announcement_dismissals" => { fr: [ "les annonces que vous avez fermées" ], en: [ "the announcements you closed" ] },
    "accounts_release_note_reads" => { fr: [ "les notes de version que vous avez vues" ], en: [ "the release notes you saw" ] },
    "accounts_identities" => { fr: [ "vos modes de connexion" ], en: [ "your sign-in methods" ] },
    "accounts_feedbacks" => { fr: [ "vos feedbacks" ], en: [ "your feedback" ] },
    "accounts_presences" => { fr: [ "les pages que vous avez ouvertes" ], en: [ "the pages you have open" ] },
    "accounts_push_devices" => { fr: [ "les téléphones où vont vos notifications" ], en: [ "the phones your notifications go to" ] },
    "game_player_states" => { fr: [ "votre dernière activité" ], en: [ "your latest activity" ] },
    "game_holdings" => { fr: [ "votre collection" ], en: [ "your collection" ] },
    "game_showcase_entries" => { fr: [ "votre vitrine" ], en: [ "your showcase" ] },
    "game_service_grades" => { fr: [ "votre profil et son lien" ], en: [ "your profile and its link" ] },
    "game_service_standings" => { fr: [ "votre profil et son lien" ], en: [ "your profile and its link" ] },
    "game_service_snapshots" => { fr: [ "votre profil et son lien" ], en: [ "your profile and its link" ] },
    "game_promotion_notices" => { fr: [ "votre profil et son lien" ], en: [ "your profile and its link" ] },
    "game_service_seats" => { fr: [ "votre profil et son lien" ], en: [ "your profile and its link" ] },
    "game_seat_notices" => { fr: [ "votre profil et son lien" ], en: [ "your profile and its link" ] },
    "game_set_tiers" => { fr: [ "vos paliers de sets" ], en: [ "your set tiers" ] },
    "game_custom_set_follows" => { fr: [ "vos sets suivis" ], en: [ "your followed sets" ] },
    "game_custom_sets" => { fr: [ "vos sets perso" ], en: [ "your custom sets" ] },
    "game_decks" => { fr: [ "vos decks" ], en: [ "your decks" ] },
    "game_arena_decks" => { fr: [ "vos decks de saison" ], en: [ "your season decks" ] },
    "game_arena_ratings" => { fr: [ "vos classements Elo de saison" ], en: [ "your season Elo ratings" ] },
    "game_capacity_slots" => { fr: [ "vos emplacements achetés" ], en: [ "your bought slots" ] },
    "game_goals" => { fr: [ "vos objectifs" ], en: [ "your goals" ] },
    "game_market_wanted" => { fr: [ "vos objectifs" ], en: [ "your goals" ] },
    "game_market_pending_wanted_refreshes" => { fr: [ "vos objectifs" ], en: [ "your goals" ] },
    "game_achievement_unlocks" => { fr: [ "vos succès" ], en: [ "your achievements" ] },
    "game_weekly_pioneers" => { fr: [ "vos succès" ], en: [ "your achievements" ] },
    "game_avatar_choices" => { fr: [ "vos succès" ], en: [ "your achievements" ] },
    "game_packs" => { fr: [ "vos capsules, ouvertes ou non" ], en: [ "your capsules, opened or not" ] },
    "game_fortunes" => { fr: [ "vos scores de chance" ], en: [ "your luck scores" ] },
    "game_daily_bonus_claims" => { fr: [ "vos bonus du jour" ], en: [ "your daily bonuses" ] },
    "game_goal_rewards" => { fr: [ "vos récompenses du quota de la semaine" ], en: [ "your weekly quota rewards" ] },
    "game_mission_completions" => { fr: [ "vos missions terminées" ], en: [ "your missions completed" ] },
    "game_friendships" => { fr: [ "vos amis" ], en: [ "your friends" ] },
    "game_squads" => { fr: [ "votre escouade" ], en: [ "your squad" ] },
    "game_squad_members" => { fr: [ "votre escouade" ], en: [ "your squad" ] },
    "game_squad_exclusions" => { fr: [ "votre escouade" ], en: [ "your squad" ] },
    "game_squad_notices" => { fr: [ "votre escouade" ], en: [ "your squad" ] },
    "game_messages" => { fr: [ "vos messages d'échange" ], en: [ "your trade messages" ] },
    "game_conversation_reads" => { fr: [ "vos messages d'échange" ], en: [ "your trade messages" ] },
    "game_squad_invitations" => { fr: [ "vos invitations" ], en: [ "your invitations" ] },
    "game_invitations" => { fr: [ "vos invitations" ], en: [ "your invitations" ] },
    "game_referrals" => { fr: [ "vos parrainages" ], en: [ "your referrals" ] },
    "game_daily_pixel_plays" => { fr: [ "vos parties du Daily Pixel" ], en: [ "your Daily Pixel games" ] },
    "game_friend_codes" => { fr: [ "votre code ami" ], en: [ "your friend code" ] },
    "game_feed_entries" => { fr: [ "vos entrées du fil d'activité\u202F: tirages, découvertes, reposts, achats annoncés dans le fil et tous les échanges qui vous nomment" ],
                             en: [ "your activity feed entries: pulls, discoveries, reposts, purchases announced in the feed and every trade that names you" ] },
    "game_feed_reactions" => { fr: [ "vos réactions aux entrées du fil" ], en: [ "your reactions to feed entries" ] },
    "game_reaction_notices" => { fr: [ "vos réactions aux entrées du fil" ], en: [ "your reactions to feed entries" ] },
    "game_bell_reads" => { fr: [ "les notifications que vous avez lues" ], en: [ "the notifications you read" ] },
    "game_personal_message_views" => { fr: [ "les messages de la Direction que vous avez vus" ], en: [ "the Direction messages you saw" ] },
    "game_profile_visits" => { fr: [ "vos visites de profils" ], en: [ "your profile visits" ] },
    "game_trade_views" => { fr: [ "la dernière ouverture de chacun de vos échanges" ], en: [ "when you last opened each of your trades" ] },
    "game_trades" => { fr: [ "Vos échanges en cours seront annulés" ], en: [ "Your open trades will be cancelled" ] }
  }.freeze

  KEPT = {
    "game_trades" => { fr: [ "vos échanges passés" ], en: [ "your past trades" ] },
    "game_duel_seum" => { fr: [], en: [] },
    "game_duel_seats" => { fr: [ "vos duels passés" ], en: [ "your past duels" ] },
    "game_duel_notices" => { fr: [ "vos duels passés" ], en: [ "your past duels" ] },
    "game_squad_war_members" => { fr: [ "vos guerres d'escouade" ], en: [ "your squad wars" ] },
    "game_first_discoveries" => { fr: [ "vos premières découvertes" ], en: [ "your first discoveries" ] },
    "game_weekly_contributions" => { fr: [ "vos contributions au quota de la semaine" ], en: [ "your contributions to the weekly quota" ] },
    "accounts_reports" => { fr: [ "les signalements" ], en: [ "reports" ] },
    "accounts_moderation_actions" => { fr: [ "l'historique de modération" ], en: [ "the moderation history" ] },
    "event_store_events" => { fr: [ "le journal des actions du jeu" ], en: [ "the log of game actions" ] },
    "game_market_listings" => { fr: [ "votre historique du marché (annonces, enchères, ordres d'achat et ventes à des ordres, cartes confiées, achats aux Archives, avis et mouvements de PiCoins, votre portefeuille vidé)" ],
      en: [ "your market history (listings, bids, buy orders and sales to orders, entrusted cards, Archive purchases, notices and PiCoin movements, your wallet emptied)" ] },
    "game_market_bids" => { fr: [ "votre historique du marché (annonces, enchères, ordres d'achat et ventes à des ordres, cartes confiées, achats aux Archives, avis et mouvements de PiCoins, votre portefeuille vidé)" ],
      en: [ "your market history (listings, bids, buy orders and sales to orders, entrusted cards, Archive purchases, notices and PiCoin movements, your wallet emptied)" ] },
    "game_market_archive_deposits" => { fr: [ "votre historique du marché (annonces, enchères, ordres d'achat et ventes à des ordres, cartes confiées, achats aux Archives, avis et mouvements de PiCoins, votre portefeuille vidé)" ],
      en: [ "your market history (listings, bids, buy orders and sales to orders, entrusted cards, Archive purchases, notices and PiCoin movements, your wallet emptied)" ] },
    "game_market_notices" => { fr: [ "votre historique du marché (annonces, enchères, ordres d'achat et ventes à des ordres, cartes confiées, achats aux Archives, avis et mouvements de PiCoins, votre portefeuille vidé)" ],
      en: [ "your market history (listings, bids, buy orders and sales to orders, entrusted cards, Archive purchases, notices and PiCoin movements, your wallet emptied)" ] },
    "game_market_ledger_entries" => { fr: [ "votre historique du marché (annonces, enchères, ordres d'achat et ventes à des ordres, cartes confiées, achats aux Archives, avis et mouvements de PiCoins, votre portefeuille vidé)" ],
      en: [ "your market history (listings, bids, buy orders and sales to orders, entrusted cards, Archive purchases, notices and PiCoin movements, your wallet emptied)" ] },
    "game_market_wallets" => { fr: [ "votre historique du marché (annonces, enchères, ordres d'achat et ventes à des ordres, cartes confiées, achats aux Archives, avis et mouvements de PiCoins, votre portefeuille vidé)" ],
      en: [ "your market history (listings, bids, buy orders and sales to orders, entrusted cards, Archive purchases, notices and PiCoin movements, your wallet emptied)" ] },
    "game_market_orders" => { fr: [ "votre historique du marché (annonces, enchères, ordres d'achat et ventes à des ordres, cartes confiées, achats aux Archives, avis et mouvements de PiCoins, votre portefeuille vidé)" ],
      en: [ "your market history (listings, bids, buy orders and sales to orders, entrusted cards, Archive purchases, notices and PiCoin movements, your wallet emptied)" ] },
    "game_market_archive_withdrawals" => { fr: [ "votre historique du marché (annonces, enchères, ordres d'achat et ventes à des ordres, cartes confiées, achats aux Archives, avis et mouvements de PiCoins, votre portefeuille vidé)" ],
      en: [ "your market history (listings, bids, buy orders and sales to orders, entrusted cards, Archive purchases, notices and PiCoin movements, your wallet emptied)" ] },
    "game_market_alt_signals" => { fr: [ "les signaux de comptes alternatifs" ], en: [ "the market's alt-account signals" ] },
    "game_market_tied_accounts" => { fr: [ "les signaux de comptes alternatifs" ], en: [ "the market's alt-account signals" ] },
    "game_market_tie_reviews" => { fr: [ "les signaux de comptes alternatifs" ], en: [ "the market's alt-account signals" ] },
    "game_market_settings" => { fr: [ "les versions des réglages du marché" ], en: [ "settings versions" ] },
    "game_market_chart_publications" => { fr: [ "les publications des graphes" ], en: [ "chart publications" ] }
  }.freeze

  def tables_naming_a_player
    connection = ActiveRecord::Base.connection
    keyed = connection.tables.select { |table| connection.foreign_keys(table).any? { it.to_table == "accounts_players" } }
    keyed + [ "accounts_players", "event_store_events" ]
  end

  test "the delete dialog names what deletion does to every table that names a player, in both locales" do
    assert_equal tables_naming_a_player.sort, (ERASED_OR_CANCELLED.keys | KEPT.keys).sort
    sign_in(@player)

    %i[fr en].each do |locale|
      get settings_path(locale:)

      note = css_select("#delete-dialog-note").text
      kept = css_select("#delete-dialog-kept").text
      ERASED_OR_CANCELLED.each_value { |words| words[locale].each { assert_includes note, it } }
      assert_no_match(/complétés|completed sets/, note)
      KEPT.each_value do |words|
        words[locale].each do |phrase|
          assert_includes kept, phrase
          assert_not_includes note, phrase
        end
      end
      assert_select "dialog#delete-dialog input#delete-confirmation[aria-describedby='delete-dialog-note delete-dialog-kept']"
    end
  end

  [ "SUPPRIMER", "supprimer", "  Supprimer \n" ].each do |word|
    test "typing #{word.inspect} deletes the account, signs the player out and lands on the landing with a toast" do
      create_pack(@player)
      token = @player.token
      sign_in(@player)

      delete account_path(locale: :fr), params: { confirmation: word }

      assert_redirected_to home_path(locale: :fr)
      assert_response :see_other
      assert_nil session[:player_id]
      assert_predicate @player.reload, :deleted?
      assert_equal 0, pack_count(@player)
      follow_redirect!
      assert_select ".landing-hero"
      assert_select ".toast", /Votre compte a été supprimé/

      get brother_path(token:, locale: :fr)
      assert_response :not_found
    end
  end

  test "the English word is DELETE, and the player's motion preference stays as a cookie" do
    @player.update!(reduced_motion: true)
    sign_in(@player)

    delete account_path(locale: :en), params: { confirmation: "delete" }

    assert_redirected_to home_path(locale: :en)
    assert_predicate @player.reload, :deleted?
    assert_equal "reduced", cookies[:motion]
    assert_equal "Your account has been deleted. Thank you for playing.", flash[:notice]
  end

  [ nil, "", "SUPPRIME", "SUPPRIMER DÉFINITIVEMENT", "DELETE", [ "SUPPRIMER" ] ].each do |word|
    test "#{word.inspect} is not the word: nothing is deleted, back to the settings with the reason" do
      create_pack(@player)
      sign_in(@player)

      delete account_path(locale: :fr), params: { confirmation: word }

      assert_redirected_to settings_path(locale: :fr)
      assert_equal "Tapez SUPPRIMER pour confirmer la suppression. Rien n'a été effacé.", flash[:alert]
      assert_not @player.reload.deleted?
      assert_equal 1, pack_count(@player)
      assert session[:player_id]
    end
  end

  test "a visitor is sent to the landing; nothing is deleted" do
    delete account_path(locale: :en), params: { confirmation: "DELETE" }

    assert_redirected_to home_path(locale: :en)
    assert_nil flash[:alert]
    assert_not @player.reload.deleted?
  end

  test "another browser still signed in as the deleted player becomes a visitor" do
    sign_in(@player)
    other_browser = open_session
    other_browser.post "/auth/steam", params: { origin: "/en" }
    other_browser.post other_browser.response.location
    assert other_browser.session[:player_id]

    delete account_path(locale: :en), params: { confirmation: "DELETE" }

    other_browser.get settings_path(locale: :en)
    other_browser.assert_redirected_to home_path(locale: :en)
    assert_nil other_browser.session[:player_id]
    other_browser.delete account_path(locale: :en), params: { confirmation: "DELETE" }
    other_browser.assert_redirected_to home_path(locale: :en)
  end
end
