require "test_helper"

class CrestComponentTest < ViewComponent::TestCase
  Crest = Struct.new(:crest_shape, :crest_pattern, :crest_color_1, :crest_color_2, :crest_icon, :crest_icon_color)

  def crest(**changes) = Crest.new(**{ crest_shape: "shield", crest_pattern: "stripes", crest_color_1: "deep", crest_color_2: "gold", crest_icon: "star", crest_icon_color: "white" }.merge(changes))

  test "a decorative crest stacks the shape, the pattern and the icon, one swatch class for each colour, with no style attribute" do
    render_inline(CrestComponent.new(squad: crest, size: 96))

    assert_selector "svg.crest.crest--size-96[aria-hidden=true][focusable=false]"
    assert_selector "svg > g.crest-swatch--deep path", minimum: 1
    assert_selector "svg > g.crest-swatch--gold path", minimum: 1
    assert_selector "svg > g.crest-swatch--white path", minimum: 1
    assert_no_selector "[style]"
  end

  test "a plain pattern draws no second colour" do
    render_inline(CrestComponent.new(squad: crest(crest_pattern: "plain")))

    assert_no_selector "g.crest-swatch--gold"
  end

  test "a labelled crest is an image named by its label" do
    render_inline(CrestComponent.new(squad: crest, label: "Shield, stripes"))

    assert_selector "svg[role=img][aria-label='Shield, stripes']"
    assert_no_selector "svg[aria-hidden]"
  end

  test "the shield and the banner, taller than the other shapes, raise the icon to balance it" do
    %w[shield banner].each do |shape|
      render_inline(CrestComponent.new(squad: crest(crest_shape: shape)))
      assert_selector "g.crest-swatch--white[transform='translate(0 -2)']"
    end

    render_inline(CrestComponent.new(squad: crest(crest_shape: "round")))
    assert_no_selector "g.crest-swatch--white[transform]"
  end

  test "a crest a script redraws keeps an empty pattern layer and carries each layer's data" do
    layers = { shape: { layer: "shape" }, pattern: { layer: "pattern" }, icon: { layer: "icon" } }
    render_inline(CrestComponent.new(squad: crest(crest_pattern: "plain"), layer_data: layers))

    assert_selector "svg > g[data-layer=shape].crest-swatch--deep path", minimum: 1
    assert_selector "svg > g[data-layer=pattern].crest-swatch--gold:empty"
    assert_selector "svg > g[data-layer=icon].crest-swatch--white path", minimum: 1
  end

  test "only the supported widths are drawn" do
    assert_raises(ArgumentError) { CrestComponent.new(squad: crest, size: 40) }
  end
end
