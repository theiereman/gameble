require "test_helper"

class ButtonComponentTest < ViewComponent::TestCase
  test "a primary button without href renders a button" do
    render_inline(ButtonComponent.new(variant: :primary)) { "Report for duty" }

    assert_selector "button.button.button--primary[type=button]", text: "Report for duty"
    assert_no_selector "a"
  end

  test "a secondary button with href renders a link" do
    render_inline(ButtonComponent.new(variant: :secondary, href: "/en")) { "Linger" }

    assert_selector "a.button.button--secondary[href='/en']", text: "Linger"
    assert_no_selector "button"
  end

  test "a link with turbo off is a full-page load" do
    render_inline(ButtonComponent.new(variant: :secondary, href: "/back-office/jobs", turbo: false)) { "Jobs" }

    assert_selector "a.button.button--secondary[href='/back-office/jobs'][data-turbo=false]", text: "Jobs"
  end

  test "a button takes the submit type" do
    render_inline(ButtonComponent.new(type: :submit)) { "Send" }

    assert_selector "button.button--primary[type=submit]"
  end

  test "a submit button carries a name and a value" do
    render_inline(ButtonComponent.new(variant: :secondary, type: :submit, name: "choice", value: "1")) { "Choose" }

    assert_selector "button.button--secondary[type=submit][name=choice][value='1']", text: "Choose"
  end

  test "a submit button can post its form to another action, and only a submit button" do
    render_inline(ButtonComponent.new(type: :submit, formaction: "/en/back-office/roadmap/preview")) { "Preview" }

    assert_selector "button[type=submit][formaction='/en/back-office/roadmap/preview']", text: "Preview"
    assert_raises(ArgumentError) { ButtonComponent.new(formaction: "/en") }
  end

  test "an aria-disabled submit button stays focusable and points at its reason" do
    render_inline(ButtonComponent.new(type: :submit, aria_disabled: true, describedby: "why")) { "Send" }

    assert_selector "button.button[type=submit][aria-disabled=true][aria-describedby=why]:not([disabled])", text: "Send"
    assert_raises(ArgumentError) { ButtonComponent.new(href: "/en", aria_disabled: true) }
  end

  test "a name and a value are refused on a link, a form button and a dialog opener" do
    [ { href: "/en" }, { href: "/en", method: :post }, { opens: "dialog" } ].each do |options|
      assert_raises(ArgumentError) { ButtonComponent.new(name: "choice", value: "1", **options) }
    end
  end

  test "a button with an href and a method renders a one-button form with its params" do
    render_inline(ButtonComponent.new(href: "/auth/steam", method: :post, params: { origin: "/fr" }, turbo: false)) { "Enlist" }

    assert_selector "form.button-form[action='/auth/steam'][method=post][data-turbo=false]"
    assert_selector "form input[type=hidden][name=origin][value='/fr']", visible: :all
    assert_selector "form button.button.button--primary[type=submit]", text: "Enlist"
    assert_no_selector "a"
  end

  test "a DELETE form button carries the method override and stays a Turbo form" do
    render_inline(ButtonComponent.new(variant: :secondary, href: "/session", method: :delete)) { "Stand down" }

    assert_selector "form.button-form[action='/session'][method=post]"
    assert_no_selector "form[data-turbo]"
    assert_selector "form input[name=_method][value=delete]", visible: :all
    assert_selector "form button.button--secondary", text: "Stand down"
  end

  test "a form button with confirm asks Turbo to confirm before sending" do
    render_inline(ButtonComponent.new(href: "/seasons/publish", method: :post, confirm: "Sure?")) { "Publish" }

    assert_selector "form.button-form[action='/seasons/publish'][data-turbo-confirm='Sure?']"
    assert_no_selector "form[data-turbo]"
    assert_selector "form button.button--primary", text: "Publish"
  end

  test "confirm and turbo off combine on the form" do
    render_inline(ButtonComponent.new(href: "/x", method: :post, confirm: "Sure?", turbo: false)) { "Go" }

    assert_selector "form[data-turbo-confirm='Sure?'][data-turbo=false]"
  end

  test "only a form button can ask for confirmation" do
    assert_raises(ArgumentError) { ButtonComponent.new(href: "/en", confirm: "Sure?") }
  end

  test "a form button needs an href" do
    assert_raises(ArgumentError) { ButtonComponent.new(method: :post) }
  end

  test "an unknown variant is refused" do
    assert_raises(ArgumentError) { ButtonComponent.new(variant: :tertiary) }
  end

  test "the danger and link variants" do
    render_inline(ButtonComponent.new(variant: :danger)) { "Delete" }
    assert_selector "button.button.button--danger", text: "Delete"

    render_inline(ButtonComponent.new(variant: :link, href: "/en/feed")) { "See all" }
    assert_selector "a.button.button--link[href='/en/feed']", text: "See all"

    render_inline(ButtonComponent.new(variant: :danger_link, opens: "report-dialog")) { "Report" }
    assert_selector "button.button.button--link.button--danger-link", text: "Report"
  end

  test "a small button" do
    render_inline(ButtonComponent.new(variant: :secondary, size: :small, href: "/en")) { "Back" }

    assert_selector "a.button.button--secondary.button--small[href='/en']"
  end

  test "an unknown size is refused" do
    assert_raises(ArgumentError) { ButtonComponent.new(size: :huge) }
  end

  test "an icon comes before the label, hidden from assistive technology" do
    render_inline(ButtonComponent.new(variant: :secondary, href: "/en", icon: "arrow-left")) { "Bridge" }

    assert_selector "a.button > svg.pixel-icon.button__icon[aria-hidden=true][focusable=false]:first-child + span.button__label", text: "Bridge"
    assert_equal "Bridge", page.find("a.button").text.strip
  end

  test "an icon in a form button and a plain button" do
    render_inline(ButtonComponent.new(href: "/session", method: :delete, icon: "close")) { "Leave" }
    assert_selector "form button.button svg.pixel-icon + span.button__label", text: "Leave"

    render_inline(ButtonComponent.new(icon: "check")) { "Done" }
    assert_selector "button.button svg.pixel-icon + span.button__label", text: "Done"
  end

  test "a disabled button is always a plain disabled button, never a link or a form" do
    render_inline(ButtonComponent.new(href: "/en/packs", method: :post, disabled: true)) { "Open" }
    assert_selector "button.button.button--primary[type=button][disabled]", text: "Open"
    assert_no_selector "form"

    render_inline(ButtonComponent.new(variant: :secondary, href: "/en", disabled: true)) { "Back" }
    assert_selector "button.button--secondary[type=button][disabled]", text: "Back"
    assert_no_selector "a"

    render_inline(ButtonComponent.new(type: :submit, disabled: true)) { "Send" }
    assert_selector "button[type=submit][disabled]"
  end

  test "a dialog opener is a plain button that opens the dialog it names" do
    render_inline(ButtonComponent.new(opens: "report-dialog")) { "Report" }

    assert_selector "button.button.button--primary[type=button][aria-haspopup=dialog]", text: "Report"
    assert_selector "button[data-controller=dialog-opener][data-action='dialog-opener#open'][data-dialog-opener-dialog-value=report-dialog]"
    assert_no_selector "form"
    assert_no_selector "a"
  end

  test "a button can name the elements that describe it" do
    render_inline(ButtonComponent.new(type: :submit, describedby: "note other")) { "Entrust" }
    assert_selector "button[type=submit][aria-describedby='note other']"

    render_inline(ButtonComponent.new(disabled: true, describedby: "note")) { "Entrust" }
    assert_selector "button[disabled][aria-describedby=note]"
  end

  test "an aria label names every kind of button" do
    render_inline(ButtonComponent.new(href: "/en/trades/new", aria_label: "Propose a trade to Sam")) { "Propose a trade" }
    assert_selector "a[aria-label='Propose a trade to Sam']", text: "Propose a trade"

    render_inline(ButtonComponent.new(opens: "friend-x", aria_label: "See the profile of Sam")) { "See the profile" }
    assert_selector "button[aria-haspopup=dialog][aria-label='See the profile of Sam']"

    render_inline(ButtonComponent.new(href: "/session", method: :delete, aria_label: "Stand down, Sam")) { "Stand down" }
    assert_selector "form button[aria-label='Stand down, Sam']"

    render_inline(ButtonComponent.new(disabled: true, aria_label: "Send to Sam")) { "Send" }
    assert_selector "button[disabled][aria-label='Send to Sam']"

    render_inline(ButtonComponent.new(aria_label: "Report Sam")) { "Report" }
    assert_selector "button[aria-label='Report Sam']"
  end

  test "a dialog opener is neither a link nor disabled" do
    assert_raises(ArgumentError) { ButtonComponent.new(opens: "report-dialog", href: "/en") }
    assert_raises(ArgumentError) { ButtonComponent.new(opens: "report-dialog", disabled: true) }
  end

  test "data reaches the button of a plain button, a submit button and a disabled button" do
    render_inline(ButtonComponent.new(data: { action: "panel#close" })) { "Close" }
    assert_selector "button.button[data-action='panel#close']", text: "Close"

    render_inline(ButtonComponent.new(type: :submit, data: { turbo_submits_with: "..." })) { "Send" }
    assert_selector "button[type=submit][data-turbo-submits-with='...']"

    render_inline(ButtonComponent.new(disabled: true, data: { tip: "soon" })) { "Soon" }
    assert_selector "button[disabled][data-tip=soon]"
  end

  test "data on a form button reaches the button, not the form" do
    render_inline(ButtonComponent.new(href: "/session", method: :delete, confirm: "Sure?", data: { action: "x#y" })) { "Leave" }

    assert_selector "form[data-turbo-confirm='Sure?'] button.button[data-action='x#y']"
    assert_no_selector "form[data-action]"
  end

  test "data joins the controller and the action of a dialog opener and refuses any other clash" do
    render_inline(ButtonComponent.new(opens: "report-dialog", data: { controller: "tip", action: "click->tip#show", tip_text: "hi" })) { "Report" }

    assert_selector "button[data-controller='dialog-opener tip'][data-action='dialog-opener#open click->tip#show'][data-tip-text=hi][data-dialog-opener-dialog-value=report-dialog]"
    assert_raises(ArgumentError) do
      render_inline(ButtonComponent.new(opens: "a", data: { dialog_opener_dialog_value: "b" })) { "Report" }
    end
  end

  test "a button can ask for the focus" do
    render_inline(ButtonComponent.new(autofocus: true)) { "Keep" }
    assert_selector "button.button[autofocus]", text: "Keep"

    render_inline(ButtonComponent.new(href: "/en", autofocus: true)) { "Back" }
    assert_selector "a.button[autofocus]"
  end

  test "a submit button picks its form method and skips validation, and only a submit button does" do
    render_inline(ButtonComponent.new(type: :submit, variant: :secondary, formmethod: :dialog, formnovalidate: true)) { "Cancel" }

    assert_selector "button.button--secondary[type=submit][formmethod=dialog][formnovalidate]", text: "Cancel"
    assert_raises(ArgumentError) { ButtonComponent.new(formmethod: :dialog) }
    assert_raises(ArgumentError) { ButtonComponent.new(formnovalidate: true) }
    assert_raises(ArgumentError) { ButtonComponent.new(type: :submit, formmethod: :dialog, opens: "dialog") }
  end

  test "a toggle button reports its pressed state" do
    render_inline(ButtonComponent.new(aria_pressed: false)) { "Flip" }
    assert_selector "button[aria-pressed=false]"

    render_inline(ButtonComponent.new(aria_pressed: true)) { "Flip" }
    assert_selector "button[aria-pressed=true]"
  end

  test "a link marks the current page, and only a link does" do
    render_inline(ButtonComponent.new(href: "/trades/new", aria_current: "page")) { "+" }
    assert_selector "a.button[href='/trades/new'][aria-current=page]"

    assert_raises(ArgumentError) { ButtonComponent.new(aria_current: "page") }
    assert_raises(ArgumentError) { ButtonComponent.new(href: "/trades", method: :post, aria_current: "page") }
  end

  test "a disabled submit button keeps its type" do
    render_inline(ButtonComponent.new(type: :submit, disabled: true, data: { target: "send" })) { "Send" }

    assert_selector "button.button[type=submit][disabled][data-target=send]"
  end

  test "a hidden button" do
    render_inline(ButtonComponent.new(hidden: true)) { "Later" }

    assert_selector "button.button[hidden]", visible: :all
  end

  test "class places the button and never changes its look" do
    render_inline(ButtonComponent.new(variant: :secondary, size: :small, class: "panel__action")) { "Go" }
    assert_selector "button.button.button--secondary.button--small.panel__action"

    render_inline(ButtonComponent.new(href: "/en", class: "panel__link")) { "Go" }
    assert_selector "a.button.button--primary.panel__link"

    assert_raises(ArgumentError) { ButtonComponent.new(class: "button--danger") }
    assert_raises(ArgumentError) { ButtonComponent.new(class: "panel__action button") }
  end

  test "a touch size keeps an icon button large at every width, and only an icon button has it" do
    render_inline(ButtonComponent.new(icon: "send", tip: "Send", size: :touch))

    assert_selector "button.button--icon.button--touch[data-tip=Send] .action-icon[aria-hidden=true] svg", count: 2
    assert_raises(ArgumentError) { ButtonComponent.new(size: :touch) }
  end

  test "a form button takes a class for its form" do
    render_inline(ButtonComponent.new(href: "/session", method: :delete, form_class: "welcome__form")) { "Leave" }

    assert_selector "form.button-form.welcome__form button.button"
    assert_raises(ArgumentError) { ButtonComponent.new(form_class: "welcome__form") }
  end
end
