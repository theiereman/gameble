module ShellHelper
  PIXEL_DIRECTORY = Rails.root.join("app/frontend/images/pixel").freeze
  PIXEL_NAME = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/

  PIXEL_CACHE = Concurrent::Map.new
  CHEVRON_SOURCE = Rails.root.join("app/frontend/images/lucide/chevron-right.svg").read.strip.freeze

  class UnknownPixelIcon < ArgumentError; end

  def pixel_icon(name, **attrs)
    trusted_svg = ShellHelper.pixel_source(name.to_s)
    attrs = attrs.merge(class: [ "pixel-icon", attrs[:class] ].compact.join(" "), aria: { hidden: true }, focusable: false)
    trusted_svg.sub("<svg ", "<svg #{tag.attributes(attrs)} ").html_safe
  end

  def action_icon(name)
    sizes = %w[small large].map { |size| pixel_icon("action-#{name}-#{size}", class: "action-icon__#{size}") }
    tag.span(safe_join(sizes), class: "action-icon", aria: { hidden: true })
  end

  def icon_button_face(icon, name)
    safe_join([ action_icon(icon), tag.span(name, class: "visually-hidden") ])
  end

  def chevron_icon(**attrs)
    attrs = attrs.merge(class: [ "chevron-icon", attrs[:class] ].compact.join(" "), aria: { hidden: true }, focusable: false)
    ShellHelper::CHEVRON_SOURCE.sub("<svg ", "<svg #{tag.attributes(attrs)} ").html_safe
  end

  def self.pixel_source(name)
    raise UnknownPixelIcon, "unknown pixel icon: #{name.inspect}" unless name.match?(PIXEL_NAME)

    cache = Rails.env.development? ? {} : PIXEL_CACHE
    cache.fetch(name) do
      path = PIXEL_DIRECTORY.join("#{name}.svg")
      raise UnknownPixelIcon, "unknown pixel icon: #{name.inspect}" unless path.file?

      cache[name] = path.read.strip.freeze
    end
  end

  def shell_version
    ShellHelper.app_version
  end

  def self.app_version(env = ENV)
    env["GAMEBLE_VERSION"].presence || env["KAMAL_VERSION"].to_s.sub(/_uncommitted_.*\z/, "")[0, 7].presence || "dev"
  end

  def back_office_page?
    controller_path.start_with?("back_office/")
  end

  def staff_queue_page?
    controller_path == "back_office/dashboard"
  end

  SCREENS = {
    "pages#home" => { top_level: true, tab: :hub, current: "page" },
    "feeds" => { label: :feed, tab: :hub, current: "page" },
    "fortune_registers" => { tab: :hub, current: "page" },
    "boosters" => { label: :booster, top_level: true, tab: :booster, current: "page" },
    "packs" => { label: :booster, tab: :booster, current: "page" },
    "library" => { tab: :sets, current: "page" },
    "library#show" => { label: :sets, top_level: true },
    "library#cards" => { label: :collection, top_level: true },
    "library#sets" => { label: :all_sets, top_level: true },
    "library#set" => { label: :set },
    "cards" => { label: :card, tab: :sets, current: "page" },
    "custom_sets" => { label: :sets, tab: :sets, current: "page" },
    "custom_sets#show" => { label: :set },
    "brotherhood_sets" => { label: :set, tab: :sets, current: "page" },
    "grand_inventories" => { tab: :sets, current: "page" },
    "pioneer_rankings" => { tab: :sets, current: "page" },
    "trades" => { label: :trades, top_level: true, tab: :trades, current: "true" },
    "trades#index" => { current: "page" },
    "markets" => { label: :market, top_level: true, tab: :trades, current: "page" },
    "market/my_bids" => { label: :my_bids, tab: :trades, current: "page" },
    "market/my_sales" => { label: :my_sales, tab: :trades, current: "page" },
    "market/listings" => { label: :listing, tab: :trades, current: "true", phone_balance: true },
    "market/shops" => { label: :shop, tab: :trades, current: "true", phone_balance: true },
    "market/archive_purchases" => { label: :shop, tab: :trades, current: "true", phone_balance: true },
    "market/orders" => { label: :order, phone_balance: true },
    "market/my_orders" => { label: :my_orders },
    "market/entrustments" => { label: :entrust, phone_balance: true },
    "market/wanted_choices" => { label: :entrust, phone_balance: true },
    "market/sales" => { label: :market, phone_balance: true },
    "market/exchanges" => { label: :exchange, phone_balance: true },
    "slot_purchases" => { label: :slot },
    "duels" => { label: :duels, top_level: true, tab: :duels, current: "page" },
    "decks" => { label: :decks, tab: :duels, current: "true" },
    "friends" => { label: :friends },
    "friend_profiles" => { label: :profile },
    "public_profiles" => { label: :profile },
    "public_profiles#set" => { label: :set },
    "settings" => { label: :profile },
    "own_profiles" => { label: :me },
    "own_profiles#show" => { top_level: true },
    "sign_ins" => { label: :sign_in },
    "achievements" => { label: :achievements },
    "pages#legal" => { label: :legal },
    "pages#how_it_works" => { label: :how_it_works },
    "daily_pixels" => { label: :daily_pixel, tab: :hub, current: "page" }
  }.freeze

  PLAYER_TABS = [
    [ :hub, "tab-hub", :home_path ],
    [ :booster, "tab-capsule", :booster_path ],
    [ :sets, "tab-sets", :library_path ],
    [ :trades, "tab-trades", :exchanges_path ],
    [ :duels, "tab-duels", :duels_path ]
  ].freeze

  def current_screen
    SCREENS.fetch(controller_path, {}).merge(SCREENS.fetch("#{controller_path}##{action_name}", {}))
  end

  def shell_top_level_screen?
    return false if current_player.nil? || back_office_page? || content_for?(:phone_back) || content_for?(:no_back)

    current_screen[:top_level].present?
  end

  def shell_tabs
    return visitor_tabs unless current_player

    screen = current_screen
    PLAYER_TABS.map { |tab, icon, path| [ tab, icon, public_send(path), (screen[:current] if screen[:tab] == tab) ] }
  end

  def visitor_tabs
    on_all_cards = controller_path == "library" && action_name == "cards"
    [
      [ :landing, "tab-hub", home_path, ("page" if controller_path == "pages" && action_name == "home") ],
      [ :all_cards, "tab-collection", library_cards_path, ("page" if on_all_cards) ]
    ]
  end

  def shell_home_label
    current_player ? t("shell.top_bar.home") : t("shell.top_bar.landing")
  end

  def shell_back_label
    current_player ? t("shell.top_bar.back") : t("shell.top_bar.back_landing")
  end

  def native_top_bar?
    hotwire_native_app? && current_player.present? && !back_office_page? && app_bridge_components.include?("top-bar")
  end

  def native_balance?
    native_top_bar? && app_bridge_components.include?("balance")
  end

  def app_bridge_components
    app_user_agent[/bridge-components: \[([^\]]*)\]/, 1].to_s.split
  end

  def native_top_bar_data
    return {} unless native_top_bar?

    { controller: "bridge--top-bar", action: "click->bridge--top-bar#navigate", "bridge--top-bar-url-value": top_bar_path }
  end

  def phone_back_link(label, path, every_width: false, **options)
    link_to path, class: class_names("button button--secondary button--small top-bar__phone-back", "top-bar__phone-back--every-width": every_width), **options do
      safe_join([ pixel_icon("arrow-left", class: "button__icon"), tag.span(label, class: "button__label") ])
    end
  end

  def sign_in_button(label, origin:, class:, aria_label: nil)
    link_to label, sign_in_path(origin:), class:, aria: { label: aria_label }.compact
  end

  def shell_screen_label
    key = screen_label_key
    t("shell.screens.#{key}") if key
  end

  def native_screen_label
    controller_path == "pages" && action_name == "home" ? t("shell.top_bar.back") : shell_screen_label
  end

  def shell_screen_labels
    key = screen_label_key
    I18n.available_locales.to_h { |locale| [ locale.to_s, t("shell.screens.#{key}", locale: locale) ] } if key
  end

  def screen_label_key
    back_office_page? ? :back_office : current_screen[:label]
  end

  def shell_bank
    return @shell_bank if defined?(@shell_bank)

    @shell_bank = @bank || (current_player && Game::BankSummary.reserve(current_player))
  end

  def shell_trades_waiting
    return @shell_trades_waiting if defined?(@shell_trades_waiting)

    @shell_trades_waiting = current_player && Game::TradesWaiting.call(current_player)
  end

  def shell_invitations_waiting
    return @shell_invitations_waiting if defined?(@shell_invitations_waiting)

    @shell_invitations_waiting = current_player && Game::InvitationsWaiting.call(current_player)
  end

  def shell_duels_in_progress
    return @shell_duels_in_progress if defined?(@shell_duels_in_progress)

    @shell_duels_in_progress = Game::DuelInProgress.badge(current_player)
  end

  def shell_achievements_unclaimed
    return @shell_achievements_unclaimed if defined?(@shell_achievements_unclaimed)

    @shell_achievements_unclaimed = Game::UnclaimedAchievements.count(current_player)
  end

  def shell_friends_online
    @shell_friends_online ||= Game::FriendsPresence.online_count(current_player)
  end

  def shell_player_pending
    shell_invitations_waiting + shell_achievements_unclaimed + shell_staff_queue_waiting
  end

  def shell_staff_queue_waiting
    return @shell_staff_queue_waiting if defined?(@shell_staff_queue_waiting)

    @shell_staff_queue_waiting = PlayerMenuPending.staff_queue_waiting(current_player)
  end

  def shell_received_challenge
    @shell_received_challenge ||= DuelChallenge.received(current_player, locale: I18n.locale)
  end

  def player_stream_tag
    return if current_player.nil? || (back_office_page? && !staff_queue_page?)

    turbo_stream_from(*PlayerStream.streamables(current_player), channel: PlayerStreamChannel)
  end

  def shell_games_by_rarity
    @shell_games_by_rarity ||= Game::HeldGames.by_rarity(current_player)
  end

  def shell_rarity_legend
    @shell_rarity_legend ||= Game::RarityLegend.call(current_player)
  end

  def shell_next_pack_in(bank)
    return if bank.nil? || bank[:reserve_full] || bank[:next_available_at].nil?

    [ (bank[:next_available_at] - Time.current).ceil, 0 ].max
  end

  DAY_SECONDS = 24 * 60 * 60

  def daily_bonus_seconds(bank)
    (bank[:next_bonus_at] - Time.current).ceil.clamp(0, DAY_SECONDS)
  end

  def format_clock(seconds)
    format("%02d:%02d:%02d", seconds / 3600, seconds % 3600 / 60, seconds % 60)
  end

  def format_remaining(seconds)
    seconds = [ seconds.to_i, 0 ].max
    hours, rest = seconds.divmod(3600)
    minutes, seconds = rest.divmod(60)
    hours.positive? ? format("%d:%02d:%02d", hours, minutes, seconds) : format("%02d:%02d", minutes, seconds)
  end

  def bank_changed_json(bank)
    { available: bank[:available], special: bank[:special], reserveFull: bank[:reserve_full], nextAvailableAt: bank[:next_available_at]&.utc&.iso8601,
      serverTime: Time.current.utc.iso8601 }.to_json
  end
end
