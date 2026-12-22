# The sets a player gathers themselves, by token; the editor's games
# arrive page by page in a frame, searched and filtered.
get "library/custom-sets/games" => "custom_sets#games", as: :custom_set_games
resources :custom_sets, path: "library/custom-sets", only: %i[create show update destroy], param: :token,
  constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
post "library/custom-sets/:token/share" => "custom_set_shares#create", as: :custom_set_share, constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
delete "library/custom-sets/:token/share" => "custom_set_shares#destroy", constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
get "brothers/:token/custom-sets/:set_token" => "public_profiles#custom_set", as: :brother_custom_set,
  constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/, set_token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
# The same album with its author's cards, as their profile opens it.
get "brothers/:token/custom-sets/:set_token/author" => "public_profiles#custom_set", as: :brother_author_custom_set, defaults: { cards_of: "author" },
  constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/, set_token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
post "brothers/:token/custom-sets/:set_token/follow" => "custom_set_follows#create", as: :brother_custom_set_follow,
  constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/, set_token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
delete "brothers/:token/custom-sets/:set_token/follow" => "custom_set_follows#destroy",
  constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/, set_token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
get "library/players-sets" => "player_sets#index", as: :player_sets
post "brothers/:token/custom-sets/:set_token/report" => "reports#custom_set", as: :brother_custom_set_report,
  constraints: { token: /[1-9A-HJ-NP-Za-km-z]{24}/, set_token: /[1-9A-HJ-NP-Za-km-z]{24}/ }
