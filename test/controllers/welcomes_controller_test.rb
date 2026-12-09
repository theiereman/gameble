require "test_helper"
require_relative "../support/steam_sign_in"

class WelcomesControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn

  STEAM_ID = "76561197960287930".freeze

  def new_player = Accounts::Player.find_by!(steam_id: STEAM_ID)

  def sign_up(origin: "/fr")
    sign_in_new_player(STEAM_ID, origin:)
    follow_redirect!
  end

  test "a new player's first hub shows the Brotherhood's welcome in French instead of the sign-in toast, then never again" do
    sign_up

    assert_nil flash[:notice]
    assert_select "#toasts > .toast", 0
    assert_select "dialog#welcome-panel.modal[aria-labelledby=welcome-title]:not([open])" do
      assert_select "p#welcome-title", "Bienvenue sur Gameble"
      assert_select "p.welcome-dialog__line", 4
      assert_select "p.welcome-dialog__line", "Autrefois bannis de la Terre, les jeux vidéo ont été sauvés grâce aux efforts de nos illustres fondateurs."
      assert_select "p.welcome-dialog__line", "Aujourd'hui, la Grande Confrérie des Gameblers a l'honneur de vous donner accès à cet héritage, " \
        "sous forme de cartes distribuées aléatoirement dans nos capsules, afin de garantir une parfaite équité entre nos membres."
      assert_select "p.welcome-dialog__line", "Il ne vous reste plus qu'à constituer votre collection."
      assert_select "p.welcome-dialog__line", "La Confrérie vous souhaite d'excellents tirages."
      assert_select "form[action='/fr/welcome'][method=post] input[name=_method][value=delete]"
      assert_select "form[action='/fr/welcome'] button.button--secondary[autofocus]", "Fermer"
      assert_select "button.modal__close[aria-label=Fermer]"
    end
    assert_select ".hub > header + #welcome-panel", 1, "after the heading in reading order"
    assert_select "#hub-title[tabindex='-1']"
    assert_select "#welcome-panel [style]", 0
    assert_no_match(/["\/=]#{new_player.id}["\/&]/, css_select("#welcome-panel").sole.to_html)
    assert_select "#welcome-panel[data-controller='welcome seen'][data-seen-url-value='/fr/welcome/seen']"
    assert new_player.welcome_pending, "the hub GET wrote nothing"

    post welcome_seen_path(locale: :fr), as: :json
    assert_response :no_content
    assert_not new_player.welcome_pending

    get home_path(locale: :fr)
    assert_select "#welcome-panel", 0
    assert_select ".welcome-dialog", 0
  end

  test "while a welcome is pending, pages turn link prefetching off, so the hub is never read ahead of a click" do
    sign_up

    get home_path(locale: :fr)
    assert_select "meta[name='turbo-prefetch'][content='false']"
    assert_select "[data-turbo-permanent]#welcome-panel"

    new_player.update_columns(welcome_pending: false)
    get home_path(locale: :fr)
    assert_select "meta[name='turbo-prefetch']", count: 0
  end

  test "the close button closes the welcome for good: from Turbo the panel is removed, without JavaScript the hub comes back without it" do
    sign_up

    delete welcome_path(locale: :fr), as: :turbo_stream
    assert_response :success
    assert_select "turbo-stream[action=remove][target=welcome-panel]"
    assert_not new_player.welcome_pending

    new_player.update_columns(welcome_pending: true)
    delete welcome_path(locale: :fr)
    assert_redirected_to home_path(locale: :fr)
    assert_response :see_other
    assert_not new_player.welcome_pending
    follow_redirect!
    assert_select "#welcome-panel", 0
  end

  test "a welcome seen twice is closed once and answers no content both times" do
    sign_up

    2.times do
      post welcome_seen_path(locale: :fr), as: :json
      assert_response :no_content
    end
    assert_not new_player.welcome_pending
  end

  test "a visitor's welcome view is refused and closes nothing" do
    post welcome_seen_path(locale: :fr), as: :json

    assert_response :unauthorized
  end

  test "a visitor cannot close a welcome" do
    delete welcome_path(locale: :fr)

    assert_redirected_to home_path(locale: :fr)
    assert_nil flash[:alert]
  end
end
