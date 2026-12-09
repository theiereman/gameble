class ButtonComponent < ViewComponent::Base
  VARIANTS = %i[primary secondary quiet danger beta link].freeze
  SIZES = %i[default small].freeze

  def initialize(variant: :primary, href: nil, type: :button, method: nil, params: {}, turbo: true, confirm: nil,
    size: :default, icon: nil, disabled: false, opens: nil, aria_label: nil, describedby: nil, rel: nil, name: nil, value: nil, aria_disabled: false, formaction: nil, form: nil, turbo_frame: nil, data: {})
    raise ArgumentError, "unknown button variant: #{variant.inspect}" unless VARIANTS.include?(variant)
    raise ArgumentError, "unknown button size: #{size.inspect}" unless SIZES.include?(size)
    raise ArgumentError, "a form button needs an href" if method && href.nil?
    raise ArgumentError, "only a form button can ask for confirmation" if confirm && method.nil?
    raise ArgumentError, "a dialog opener is a plain button" if opens && (href || disabled)
    raise ArgumentError, "only a plain or submit button carries a name and a value" if (name || value) && (href || method || opens)
    raise ArgumentError, "only a submit button carries a form action" if formaction && type != :submit
    raise ArgumentError, "only a submit button names its form" if form && type != :submit
    raise ArgumentError, "only a plain or submit button can be aria-disabled" if aria_disabled && (href || method || opens || disabled)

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
    @form = form
    @turbo_frame = turbo_frame
    @data = data
  end

  private
    def classes
      [ "button", "button--#{@variant}", ("button--small" if @size == :small) ].compact.join(" ")
    end

    def label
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

    def field_options = { name: @name, value: @value, formaction: @formaction, form: @form }.compact

    def aria_options
      aria = { label: @aria_label, describedby: @describedby, disabled: (true if @aria_disabled) }.compact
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
