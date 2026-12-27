Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # The worker that keeps the booster screen for offline visits, served at the root so its scope is the whole site.
  get "service-worker" => "service_workers#show", as: :pwa_service_worker, constraints: { format: "js" }

  # Every page lives under its locale, the first segment of the URL.
  scope ":locale", locale: /en|fr/ do
    root "pages#home", as: :home
    # The landing once lived here; its links lead to the root.
    get "landing", to: redirect("/%{locale}", status: 301)
    # Where a visitor chooses how to sign in; the sign-in buttons across the site lead here.
    get "sign-in" => "sign_ins#show", as: :sign_in
    # Where Clerk returns to after an OAuth hop; the same screen, finishing the sign-in.
    get "sign-in/callback" => "sign_ins#show", as: :sign_in_callback, defaults: { mode: "callback" }
    # The browser posts here once Clerk holds a session: the server checks it and opens its own.
    post "auth/clerk" => "clerk_sessions#create", as: :clerk_session
    get "native/sign-in/:state" => "native_sign_ins#show", as: :native_sign_in, constraints: { state: NativeSignIn::STATE }
    post "native/sign-in/:state" => "native_sign_ins#create", constraints: { state: NativeSignIn::STATE }
    post "native/session" => "native_sessions#create", as: :native_session
    post "native/push-devices" => "push_devices#create", as: :push_devices
    # A signed-in player adding Discord, Google or an email code to their account.
    post "settings/sign-ins" => "sign_in_methods#create", as: :settings_sign_ins
    # A signed-in player without Steam asking to link it: the Steam return then adds it to their account.
    post "settings/steam" => "steam_links#create", as: :settings_steam
    # The public roadmap, every milestone and story staff chose to show.
    get "roadmap" => "roadmaps#show", as: :roadmap
    # The trades tab: the sub-tab the player last used, between friends or the market.
    get "exchanges" => "exchanges#show", as: :exchanges
    post "exchanges/tab" => "exchange_tabs#create", as: :exchanges_tab
    get "market" => "markets#show", as: :market
    # Where a player gives spare copies to the Brotherhood for PiCoins.
    get "market/entrust" => "market/entrustments#new", as: :new_market_entrustment
    get "market/entrust/cards/:slug" => "market/entrustments#new", as: :new_market_card_entrustment
    get "market/entrust/matching" => "market/entrustments#matching", as: :market_entrustment_matches
    post "market/entrust" => "market/entrustments#create", as: :market_entrustments
    # The entrusting screen's second step: what to do with each wanted copy set apart, the copies named in the address.
    get "market/entrust/wanted" => "market/wanted_choices#new", as: :new_market_wanted_choice
    get "market/entrust/wanted/preview" => "market/wanted_choices#preview", as: :market_wanted_choices_preview, defaults: { format: :json }
    post "market/entrust/wanted" => "market/wanted_choices#create", as: :market_wanted_choices
    get "market/sell" => "market/sales#new", as: :new_market_sale
    get "market/sell/preview" => "market/sales#preview", as: :market_sale_preview, defaults: { format: :json }
    get "market/sell/cards/:slug" => "market/sales#new", as: :new_market_card_sale
    post "market/sell" => "market/sales#create", as: :market_sales
    # One listing, read by its token.
    get "market/listings/:token" => "market/listings#show", as: :market_listing
    post "market/listings/:token/bids" => "market/bids#create", as: :market_listing_bids
    post "market/listings/:token/cancellation" => "market/cancellations#create", as: :market_listing_cancellation
    # A seller's own listings.
    get "market/my-sales" => "market/my_sales#show", as: :market_my_sales
    # The auctions a player bid on.
    get "market/my-bids" => "market/my_bids#show", as: :market_my_bids
    # A buy order on every edition of one card, and a player's open orders.
    get "market/order/cards/:slug" => "market/orders#new", as: :new_market_card_order
    post "market/order/cards/:slug" => "market/orders#create", as: :market_card_orders
    get "market/my-orders" => "market/my_orders#show", as: :market_my_orders
    # The player's copies other players want.
    get "market/buyers" => "market/buyers#show", as: :market_buyers
    patch "market/orders/:token" => "market/orders#update", as: :market_order
    post "market/orders/:token/cancellation" => "market/order_cancellations#create", as: :market_order_cancellation
    # The Brotherhood's shop, selling the Archives' copies at a fixed price, and the purchase of one edition.
    get "market/shop" => "market/shops#show", as: :market_shop
    get "market/shop/cards/:slug/seasons/:number" => "market/archive_purchases#new", as: :new_market_archive_purchase, constraints: { number: /\d+/ }
    post "market/shop/cards/:slug/seasons/:number" => "market/archive_purchases#create", as: :market_archive_purchase, constraints: { number: /\d+/ }
    # The Brotherhood's Exchange: the economy's public charts.
    get "market/exchange" => "market/exchanges#show", as: :market_exchange
    # One published chart, cached by version, embedded by the exchange page.
    get "charts/:kind/:version" => "chart_fragments#show", as: :chart_fragment, constraints: { kind: /reactor|rarity_prices|edition_sales/, version: /[\w-]+/ }
    # The daily puzzle: the page holds the current step's image by token and nothing that names the game.
    get "daily-pixel" => "daily_pixels#show", as: :daily_pixel
    get "daily-pixel/panel" => "daily_pixel_panels#show", as: :daily_pixel_panel
    get "daily-pixel/search" => "daily_pixel_searches#show", as: :daily_pixel_search
    post "daily-pixel/answers" => "daily_pixel_answers#create", as: :daily_pixel_answers
    post "daily-pixel/capsule" => "daily_pixel_capsules#create", as: :daily_pixel_capsule
    # The visitor's motion switch, written into the motion cookie.
    post "motion" => "motions#create", as: :motion

    # Opening a pack from the hub, and the list of its cards, by token.
    resources :packs, only: %i[create show], param: :token
    # The booster posts how a capsule was revealed once its last card is face up.
    post "packs/:token/reveal" => "pack_reveals#create", as: :pack_reveal, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    # The booster screen, where a pack is opened: its root controller sends the
    # opening exchange to packs#create.
    resource :booster, only: :show
    # What an empty reserve proposes, loaded in a frame once the reserve runs out.
    resource :packs_chip, path: "packs-chip", only: :show
    # The top bar's values, read again by the app when a screen comes back into view.
    resource :top_bar, path: "top-bar", only: :show
    resource :rarity_legend, path: "rarity-legend", only: :show
    # What is new for the player, the lines of the header's bell, in a frame.
    resource :bell, only: :show
    # Bell lines read on one device leave the bell on every other device.
    post "bell/read" => "bell_reads#create", as: :bell_read
    # What awaits staff, the list in the back-office dashboard's panel, in a frame; a squad name is kept or refused from it.
    resource :staff_queue, path: "staff-queue", only: :show
    post "staff-queue/names/:token/keep" => "staff_queue_names#keep", as: :staff_queue_name_keep, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "staff-queue/names/:token/refuse" => "staff_queue_names#decline", as: :staff_queue_name_decline, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "staff-queue/set-names/:token/keep" => "staff_queue_set_names#keep", as: :staff_queue_set_name_keep, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "staff-queue/set-names/:token/refuse" => "staff_queue_set_names#decline", as: :staff_queue_set_name_decline, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    %w[linked unlinked].each do |decision|
      post "staff-queue/ties/:account_token/:other_token/#{decision}" => "staff_queue_ties##{decision}", as: :"staff_queue_tie_#{decision}",
        constraints: { account_token: /[1-9A-HJ-NP-Za-km-z]{24}/, other_token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    end
    post "service-note/fold" => "service_note_folds#create", as: :service_note_fold
    # The hub says a personal message of the Direction is on screen, which marks its mechanism seen by the player.
    post "personal-message/:situation/:register/:mechanism/seen" => "personal_message_seens#create", as: :personal_message_seen,
      constraints: { situation: /[a-z_]+/, register: /[a-z]+/, mechanism: /[a-z0-9_]+/ }

    # The collection, reached from the hub's menu: its entry, the player's
    # sets; the grid of every card of the season; every set behind a search.
    resource :library, controller: :library, only: :show
    get "library/in-progress" => "library#in_progress", as: :library_in_progress
    get "library/cards" => "library#cards", as: :library_cards
    get "library/sets" => "library#sets", as: :library_sets
    # The Brotherhood's collection, open without an account; seasons=current narrows it to the published season.
    get "brotherhood" => "grand_inventories#show", as: :grand_inventory
    get "brotherhood/sets" => "grand_inventories#sets", as: :grand_inventory_sets
    # The Brotherhood once lived under "inventory"; its old addresses lead to the same page, query kept.
    get "inventory(/*rest)" => redirect(status: 301) { |params, request|
      [ "/#{params[:locale]}/brotherhood", params[:rest] ].compact.join("/") + (request.query_string.present? ? "?#{request.query_string}" : "")
    }
    draw :custom_sets
    # The Duels screen: the player's decks.
    get "duels" => "duels#show", as: :duels
    # What a player writes about a feature staff asked them to test.
    resource :feedback, only: %i[new create]
    # A player's decks, by token: the editor keeps its changes until Save sends the name and the eight places at once;
    # the player's cards arrive in it page by page.
    get "duels/decks/collection" => "deck_collections#show", as: :deck_collection
    resources :decks, path: "duels/decks", only: %i[index new create show update destroy], param: :token,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    # A player's season decks: fifteen games of the season pool they own, saved at once.
    resources :arena_decks, path: "duels/season-decks", only: %i[index new create edit update destroy], param: :token,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    get "duels/ranking" => "duel_rankings#show", as: :duel_ranking
    # A practice duel against the bot, then a duel by its token: its board and each turn's placement.
    post "duels/practice" => "duel_practices#create", as: :duel_practice
    post "duels/guide" => "duel_guides#create", as: :duel_guide
    post "duels/practice/:token/leave" => "duel_practices#leave", as: :leave_duel_practice, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    get "duels/:token" => "duels#play", as: :duel, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "duels/:token/placements" => "duel_placements#create", as: :duel_placements, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "duels/:token/seen" => "duel_seens#create", as: :duel_seen, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "duels/challenges" => "duel_challenges#create", as: :duel_challenges
    # A sent challenge as its waiting sheet shows it, reloaded as the friend answers.
    get "duels/:token/challenge" => "duel_challenges#show", as: :duel_challenge, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "duels/:token/accept" => "duel_challenges#accept", as: :accept_duel_challenge, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "duels/:token/refuse" => "duel_challenges#decline", as: :refuse_duel_challenge, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "duels/:token/cancel" => "duel_challenges#cancel", as: :cancel_duel_challenge, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    # A player's goals, each named by its set: a kind and key, or a custom
    # set's token, never a position.
    post "library/goals" => "goals#create", as: :library_goals
    delete "library/goals" => "goals#destroy"
    # The next goal, custom set, deck or sale slot, by its number: the purchase confirmation, then the purchase.
    get "slots/:capacity/:slot" => "slot_purchases#new", as: :new_slot_purchase, constraints: { capacity: /goals|custom-sets|decks|sales/, slot: /\d+/ }
    post "slots/:capacity/:slot" => "slot_purchases#create", as: :slot_purchase, constraints: { capacity: /goals|custom-sets|decks|sales/, slot: /\d+/ }
    # One set's album, by kind and key, never by id.
    get "library/:kind/:key" => "library#set", as: :library_set, constraints: { kind: Catalog::SetKind::PATTERN }
    get "brotherhood/:kind/:key" => "brotherhood_sets#show", as: :brotherhood_set, constraints: { kind: Catalog::SetKind::PATTERN }
    # The collection's watermark: the page posts the latest gain it showed
    # as new.
    post "library/seen" => "collection_seen#create", as: :library_seen
    get "brotherhood/pioneers" => "pioneer_rankings#show", as: :pioneer_ranking

    # A player's public profile, by their token (24 base58 characters, as
    # has_secure_token makes them, never an id): their sets, and one of
    # their sets' albums.
    resources :brothers, only: :show, param: :token, controller: :public_profiles,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    # Reporting a player from their profile, by token.
    post "brothers/:token/report" => "reports#create", as: :brother_report,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    # Inviting a player from their profile, or accepting their invitation.
    post "brothers/:token/invitation" => "brother_invitations#create", as: :brother_invitation,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "brothers/:token/visit" => "profile_visits#create", as: :profile_visit,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    get "brothers/:token/summary" => "public_profiles#summary", as: :brother_summary,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    get "brothers/:token/services" => "service_stars#show", as: :brother_services,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    get "brothers/:token/library" => "public_profiles#collection", as: :brother_collection,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    get "brothers/:token/library/:kind/:key" => "public_profiles#set", as: :brother_set,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/, kind: Catalog::SetKind::PATTERN }
    # The old share links, which named the sharer's token, lead to the
    # card's own page (a shared link shows only the card), on the public
    # base (PUBLIC_URL), never the request's Host. The token is ignored,
    # never looked up.
    old_share_link = lambda do |params, _request|
      path = "/#{params[:locale]}/cards/#{ActionDispatch::Journey::Router::Utils.escape_segment(params[:slug])}"
      path += "/seasons/#{params[:number]}" if params[:number]
      "#{Rails.configuration.x.public_url}#{path}"
    end
    get "brothers/:token/cards/:slug" => redirect(&old_share_link),
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    get "brothers/:token/cards/:slug/seasons/:number" => redirect(&old_share_link),
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/, number: /\d+/ }

    # A card's detail, by its slug, never by id: in the published season,
    # or in the season numbered (the form a share link takes).
    get "cards/:slug" => "cards#show", as: :card
    get "cards/:slug/seasons/:number" => "cards#show", as: :card_season, constraints: { number: /\d+/ }
    # The friends holding a card, on their own, which the app opens as a native sheet.
    get "cards/:slug/seasons/:number/holders" => "card_holder_sheets#show", as: :card_holders, constraints: { number: /\d+/ }
    post "cards/:slug/seasons/:number/repost" => "reposts#create", as: :card_repost
    # Adding a held card to the player's profile showcase, taking it out, or
    # moving it one place earlier or later.
    post "cards/:slug/seasons/:number/showcase" => "showcases#create", as: :card_showcase
    patch "cards/:slug/seasons/:number/showcase" => "showcases#update"
    delete "cards/:slug/seasons/:number/showcase" => "showcases#destroy"

    # Collecting the daily bonus from the hub.
    resource :daily_bonus, path: "daily-bonus", only: :create
    post "missions/waiting" => "waiting_mission_capsules#create", as: :waiting_mission_capsules
    post "missions/:day/:mission" => "mission_capsules#create", as: :mission_capsule, constraints: { day: /\d{4}-\d{2}-\d{2}/, mission: /[a-z_]+/ }
    post "goal-rewards/:week" => "goal_rewards#create", as: :goal_reward, constraints: { week: /\d{4}-\d{2}-\d{2}/ }
    resource :welcome, only: :destroy
    # The hub says its welcome panel is on screen, which closes the welcome for good.
    post "welcome/seen" => "welcomes#seen", as: :welcome_seen
    # Closing the red announcement banner: remembered for the player, or in a cookie for a visitor.
    post "announcements/:token/dismissal" => "announcement_dismissals#create", as: :announcement_dismissal,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    # The screen shown once before the hub after a season is published; its
    # POST receives the allocation if pending and marks it seen.
    resource :season_allocation, path: "season-allocation", only: %i[show create]

    # The player's settings: language, reduced motion and sign-out. GET
    # reads; PATCH writes.
    resource :settings, only: %i[show update]
    # The player's dressing once had its own page; the Me page now holds it.
    get "personalization", to: redirect("/%{locale}/me", status: 301), as: :personalization
    patch "personalization/title" => "profile_titles#update", as: :personalization_title
    patch "personalization/avatar" => "profile_avatars#update", as: :personalization_avatar
    patch "personalization/avatar-animation" => "avatar_animations#update", as: :personalization_avatar_animation
    patch "personalization/name" => "profile_names#update", as: :personalization_name
    patch "personalization/back" => "card_backs#update", as: :personalization_back
    patch "personalization/theme" => "menu_themes#update", as: :personalization_theme
    # The profile visibility row of the settings.
    patch "settings/visibility" => "settings#visibility", as: :settings_visibility
    # The rarity aura row of the settings.
    patch "settings/rarity-aura" => "settings#rarity_aura", as: :settings_rarity_aura
    # The Steam library sync row of the settings, for a player with a Steam identity.
    patch "settings/steam-library" => "settings#steam_library", as: :settings_steam_library
    post "settings/steam-library/sync" => "settings#sync_steam_library", as: :settings_steam_library_sync
    # Deleting the player's own account, from the settings' delete dialog.
    resource :account, only: :destroy
    resource :data_export, only: %i[show create], path: "settings/export", as: :settings_export
    resource :friends, only: :show
    post "friends/referral-capsules" => "referral_capsules#create", as: :referral_capsules
    get "friends/search" => "friend_searches#show", as: :friend_search
    resource :achievements, only: :show
    post "achievements/:achievement/claim" => "achievement_claims#create", as: :claim_achievement,
      constraints: { achievement: /[a-z0-9_]+/ }
    get "friends/:token" => "friend_profiles#show", as: :friend_profile,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "friends/:token/remove" => "friends#remove", as: :remove_friend,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }

    # Squads: the player's own squad (or the directory without one), the directory, a squad's page at its three addresses, and what a player does there.
    get "squad" => "own_squads#show", as: :own_squad
    get "squads" => "squads#index", as: :squads
    get "war" => "wars#show", as: :war
    get "war/duels/:token" => "war_duels#show", as: :war_duel, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "squads" => "squads#create"
    post "squad/leave" => "squad_leaves#create", as: :leave_squad
    get "squads/:token" => "squads#show", as: :squad, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    get "squads/:token/record" => "squads#record", as: :squad_record, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    get "squads/:token/settings" => "squads#settings", as: :squad_settings, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "squads/:token/report" => "reports#squad", as: :squad_report, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "messages/:token/report" => "reports#message", as: :message_report, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "squads/:token/join" => "squad_joins#create", as: :squad_join, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "squads/:token/leadership" => "squad_leaderships#create", as: :squad_leadership, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "squads/:token/removal" => "squad_removals#create", as: :squad_removal, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    patch "squads/:token/name" => "squad_names#update", as: :squad_rename, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    patch "squads/:token/visibility" => "squad_visibilities#update", as: :squad_visibility, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "squads/:token/invitations" => "squad_invitations#create", as: :squad_invitations, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "squads/:token/invitation" => "squad_invitation_answers#create", as: :squad_invitation_answer, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    # A member as the squad's own members see them, with what the leader does to them; the app opens it in a dialog.
    get "squads/:token/members/:member_token" => "squad_members#show", as: :squad_member,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/, member_token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    get "squads/:token/crest" => "squad_crests#edit", as: :squad_crest, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    patch "squads/:token/crest" => "squad_crests#update", constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }

    # The activity feed: public, read only.
    get "feed" => "feeds#show", as: :feed
    # The feed's type choice on its own, which the app opens as a native sheet.
    get "feed/types" => "feed_type_sheets#show", as: :feed_types
    # An entry's reactions, by its token: the bar a lazy frame loads, a player's reaction and its removal.
    get "feed/entries/:token/reactions" => "reactions#show", as: :feed_entry_reactions,
      constraints: { token: /\h{8}-\h{4}-\h{4}-\h{4}-\h{12}/ }
    post "feed/entries/:token/reaction" => "reactions#create", as: :feed_entry_reaction,
      constraints: { token: /\h{8}-\h{4}-\h{4}-\h{4}-\h{12}/ }
    delete "feed/entries/:token/reaction" => "reactions#destroy",
      constraints: { token: /\h{8}-\h{4}-\h{4}-\h{4}-\h{12}/ }
    # This week's luck leaderboard: public, read only.
    get "register" => "fortune_registers#show", as: :fortune_register
    post "friends/invitations" => "invitations#create", as: :invitations
    post "friends/invitations/:token/accept" => "invitations#accept", as: :accept_invitation,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "friends/invitations/:token/ignore" => "invitations#ignore", as: :ignore_invitation,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "friends/invitations/:token/cancel" => "invitations#cancel", as: :cancel_invitation,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    get "invite/:token" => "invite_links#show", as: :invite_link,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "invite/:token" => "invite_links#create",
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    resources :trades, only: %i[index show new create], param: :token,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ } do
      collection do
        get :faces
      end
      member do
        get :counter, action: :edit
        post :counter
        post :accept
        post :decline
        post :cancel
        post :duel
        post "duel/accept", action: :accept_duel, as: :accept_duel
        post "duel/refuse", action: :refuse_duel, as: :refuse_duel
        post "duel/withdraw", action: :withdraw_duel, as: :withdraw_duel
      end
    end
    post "trades/:token/seen" => "trade_seens#create", as: :trade_seen,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "trades/:token/messages" => "trade_messages#create", as: :trade_messages,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "trades/:token/messages/read" => "trade_message_reads#create", as: :trade_message_reads,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
    post "links/:link/opened" => "external_link_opens#create", as: :link_open
    # The phone's Me tab opens the player's own profile.
    get "me" => "own_profiles#show", as: :me
    # Every card the player holds, each chosen for the showcase or taken out in one tap.
    get "me/showcase" => "showcase_editors#show", as: :edit_showcase
    # The notes of the running release on their own, which the app opens as a native sheet over the hub.
    get "me/sheets/release-note" => "release_note_sheets#show", as: :release_note_sheet
    # One of the profile's choice sheets on its own, which the app opens as a native sheet.
    get "me/sheets/:sheet" => "own_profile_sheets#show", as: :me_sheet, constraints: { sheet: /title|avatar|name|back|theme/ }
    # Trades, friends and the feed once shared one screen here; its links lead to the friends.
    get "social", to: redirect("/%{locale}/friends"), as: :social
    get "more", to: redirect("/%{locale}/me", status: 301), as: :more
    get "legal" => "pages#legal", as: :legal
    get "credits" => "pages#credits", as: :credits
    # The rules of the game, readable signed out.
    get "how-it-works" => "pages#how_it_works", as: :how_it_works
    # Every release note players were shown, newest first, as the hub's dialog draws them.
    get "release-notes" => "release_notes#index", as: :release_notes
    # The release note dialog or sheet says it is on screen, which marks the note seen by the player.
    post "release-notes/:token/view" => "release_notes#view", as: :release_note_view,
      constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }

    # Staff only: moderators and administrators.
    get "back-office" => "back_office/dashboard#show", as: :back_office

    # The back-office pages, staff only; each policy says which staff role.
    draw :back_office
  end

  # The job queue, administrators only: Mission Control Jobs behind
  # BackOffice::JobsBaseController. Engine routes, outside the locale scope.
  mount MissionControl::Jobs::Engine, at: "/back-office/jobs"

  # Steam sign-in. OmniAuth answers POST /auth/steam itself; Steam
  # comes back to the callback, and any failure lands on /auth/failure.
  # rack-openid turns Steam's GET back into the POST that omniauth-openid
  # asked for (`_method=post` in return_to), so the callback is a POST.
  post "auth/steam/callback" => "sessions#create", as: :steam_callback
  get "auth/failure" => "sessions#failure", as: :auth_failure
  resource :session, only: :destroy

  # A shared card's preview image, by its token (never an id), the same in
  # every language: outside the locale scope, built with `locale: nil`.
  get "share-images/:token.png" => "share_images#show", as: :share_image, format: false,
    constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }

  # A step of today's puzzle, by the puzzle's token and the step's: outside the locale scope, built with `locale: nil`.
  get "daily-pixel/:puzzle_token/:token.png" => "daily_pixel_images#show", as: :daily_pixel_image, format: false,
    constraints: { puzzle_token: /[1-9A-HJ-NP-Za-km-z]{24}/, token: /[1-9A-HJ-NP-Za-km-z]{24}/ }

  get "robots.txt" => "robots#show", format: false
  get "llms.txt" => "llms#show", format: false
  get "sitemap.xml" => "sitemaps#show", defaults: { format: :xml }, format: false

  # Development only: "/" signs in as a fake player and opens the starting
  # screen (DEV_START_PATH), with no Steam or Clerk; see DevSignInsController.
  if Rails.env.development?
    get "dev/sign-in" => "dev_sign_ins#show", as: :dev_sign_in
    root "dev_sign_ins#show", as: :dev_root
  end

  # "/" sends a first visit to the locale its browser prefers.
  root "locales#redirect"
end
