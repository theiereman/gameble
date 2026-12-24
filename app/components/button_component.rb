# class: positions the button in its layout and never changes its look.
class ButtonComponent < ViewComponent::Base
  VARIANTS = %i[primary secondary quiet danger beta link danger_link ready].freeze
  SIZES = %i[default small touch].freeze
  LOOKS = { danger_link: "button--link button--danger-link" }.freeze

  def initialize(variant: :primary, href: nil, type: :button, method: nil, params: {}, turbo: true, confirm: nil,
    size: :default, icon: nil, disabled: false, opens: nil, aria_label: nil, describedby: nil, rel: nil, name: nil, value: nil, aria_disabled: false, formaction: nil, formmethod: nil, formnovalidate: false, form: nil, turbo_frame: nil,
    autofocus: false, aria_pressed: nil, aria_current: nil, hidden: false, form_class: nil, tip: nil, class: nil, data: {})
    placement = binding.local_variable_get(:class)
    raise ArgumentError, "unknown button variant: #{variant.inspect}" unless VARIANTS.include?(variant)
    raise ArgumentError, "unknown button size: #{size.inspect}" unless SIZES.include?(size)
    raise ArgumentError, "a tip names a button that shows only its icon" if tip && icon.nil?
    raise ArgumentError, "only a button that shows only its icon keeps its touch size on a wide screen" if size == :touch && tip.nil?
    raise ArgumentError, "a form button needs an href" if method && href.nil?
    raise ArgumentError, "only a form button can ask for confirmation" if confirm && method.nil?
    raise ArgumentError, "a dialog opener is a plain button" if opens && (href || disabled)
    raise ArgumentError, "only a plain or submit button carries a name and a value" if (name || value) && (href || method || opens)
    raise ArgumentError, "only a submit button carries a form action" if formaction && type != :submit
    raise ArgumentError, "only a submit button names its form" if form && type != :submit
    raise ArgumentError, "only a submit button carries a form method" if formmethod && type != :submit
    raise ArgumentError, "only a submit button skips form validation" if formnovalidate && type != :submit
    raise ArgumentError, "a form method or a skipped validation belongs to a plain submit button, not a link or a form button" if (formmethod || formnovalidate) && (href || method || opens)
    raise ArgumentError, "only a form button has a form class" if form_class && method.nil?
    raise ArgumentError, "class only places the button in its layout, it never carries the button's look" if placement.to_s.split.any? { it.start_with?("button") }
    raise ArgumentError, "only a plain or submit button can be aria-disabled" if aria_disabled && (href || method || opens || disabled)
    raise ArgumentError, "only a link marks the current page" if aria_current && (href.nil? || method)

    @variant = variant
    @href = href
    @type = type
    @method = method
    @params = params
    @turbo = turbo
    @confirm = confirm
    @size = size
    @icon = icon
    @disabled = disabled
    @opens = opens
    @aria_label = aria_label
    @describedby = describedby
    @rel = rel
    @name = name
    @value = value
    @aria_disabled = aria_disabled
    @formaction = formaction
    @formmethod = formmethod
    @formnovalidate = formnovalidate
    @form = form
    @autofocus = autofocus
    @aria_pressed = aria_pressed
    @aria_current = aria_current
    @hidden = hidden
    @form_class = form_class
    @placement = placement
    @turbo_frame = turbo_frame
    @tip = tip
    @data = tip ? data.merge(tip:) : data
  end

  private
    def classes
      [ "button", LOOKS.fetch(@variant, "button--#{@variant}"), ("button--#{@size}" unless @size == :default), ("button--icon" if @tip), @placement ].compact.join(" ")
    end

    def label
      return helpers.icon_button_face(@icon, @tip) if @tip
      return content unless @icon

      safe_join([ helpers.pixel_icon(@icon, class: "button__icon"), tag.span(content, class: "button__label") ])
    end

    def opener_options
      { aria: { haspopup: "dialog", label: @aria_label, describedby: @describedby }.compact,
        data: merged_data({ controller: "dialog-opener", action: "dialog-opener#open", dialog_opener_dialog_value: @opens }) }
    end

    def merged_data(own)
      own.merge(@data) do |key, own_value, given|
        raise ArgumentError, "data-#{key} is already set by the button" unless %i[controller action].include?(key)

        "#{own_value} #{given}"
      end
    end

    def button_data = @data.empty? ? {} : { data: @data }

    def field_options
      { name: @name, value: @value, formaction: @formaction, formmethod: @formmethod, formnovalidate: (true if @formnovalidate), form: @form }.compact
    end

    def state_options = { autofocus: (true if @autofocus), hidden: (true if @hidden) }.compact

    def form_class = [ "button-form", @form_class ].compact.join(" ")

    def aria_options
      aria = { label: @aria_label, describedby: @describedby, disabled: (true if @aria_disabled), pressed: @aria_pressed&.to_s, current: @aria_current }.compact
      aria.empty? ? {} : { aria: }
    end

    def form_options
      data = {}
      data[:turbo] = false unless @turbo
      data[:turbo_confirm] = @confirm if @confirm
      data[:turbo_frame] = @turbo_frame if @turbo_frame
      data.merge!(@data) if @href && !@method
      data.empty? ? {} : { data: data }
    end
end
