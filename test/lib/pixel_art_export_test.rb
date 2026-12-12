require "test_helper"
require "open3"
require "tmpdir"

# The exported pixel art: the files under
# app/frontend/images/pixel/ are exactly what script/pixel_art/export.mjs
# writes, so an icon, a card back, the canister, the planet or an avatar is
# changed in the script, never by hand.
class PixelArtExportTest < ActiveSupport::TestCase
  PIXEL_DIR = Rails.root.join("app/frontend/images/pixel")
  BACK_NAMES = %w[standard emeraude amethyste rubis argent etoile-dor aurore centurion trefle-fane assidu siege-social contrat duelliste].freeze
  # Half of each card size: one art pixel is 2 CSS px.
  BACK_SIZES = { "xs" => [ 50, 75 ], "s" => [ 56, 84 ], "m" => [ 80, 120 ], "l" => [ 104, 156 ], "xl" => [ 120, 180 ] }.freeze
  AVATAR_COLOURS = %w[blue pink gold jade orange lavender grey violet].freeze

  test "the committed pixel art matches the export script" do
    output, status = export("--check")

    assert_predicate status, :success?, output
  end

  # One export folder serves every run that needs one: each export of the art takes seconds.
  test "a second export changes no file; the review sheet holds every file and makes no request; the check names a stray file, then a missing one" do
    Dir.mktmpdir do |dir|
      export("--out", dir)
      before = snapshot(dir)

      output, status = export("--out", dir)

      assert_predicate status, :success?, output
      assert_equal before, snapshot(dir)

      sheet = File.join(dir, "sheet.html")
      output, status = export("--sheet", sheet, "--out", dir)

      assert_predicate status, :success?, output
      html = File.read(sheet)
      Dir.children(dir).without("sheet.html").each { |file| assert_includes html, file }
      assert_no_match(/http/, html)

      File.delete(sheet)
      File.write(File.join(dir, "stray.png"), "")
      output, status = export("--check", "--out", dir)

      assert_not_predicate status, :success?
      assert_match(/not exported: .*stray\.png/, output)

      File.delete(File.join(dir, "stray.png"))
      File.delete(File.join(dir, "back-aurore-m.png"))
      output, status = export("--check", "--out", dir)

      assert_not_predicate status, :success?
      assert_match(/differs: .*back-aurore-m\.png/, output)
    end
  end

  test "the review sheet needs a path" do
    output, status = export("--sheet")

    assert_not_predicate status, :success?
    assert_match(/usage/, output)
  end

  test "the committed PNGs have their art sizes" do
    BACK_NAMES.product(BACK_SIZES.to_a).each do |name, (size, dimensions)|
      assert_equal dimensions, png_size("back-#{name}-#{size}.png"), "back-#{name}-#{size}.png"
    end
    caps = %w[canister-cap-top.png canister-body.png canister-cap-bottom.png].map { |file| png_size(file) }
    assert_equal [ 100 ], caps.map(&:first).uniq
    assert_equal 150, caps.sum(&:last)
    assert_equal [ 200, 200 ], png_size("planet.png")
    AVATAR_COLOURS.each { |colour| assert_equal [ 16, 16 ], png_size("avatar-#{colour}.png"), colour }
  end

  test "every avatar has a moving twin: the still drawing, then overlays shown in turn by a stepped loop" do
    stills = PIXEL_DIR.glob("avatar-*.svg").reject { it.basename.to_s.end_with?("-animated.svg") }
    assert_equal 21, stills.size

    stills.each do |still|
      moving = PIXEL_DIR.join(still.basename.to_s.sub(".svg", "-animated.svg")).read
      drawing = still.read[/<svg[^>]*>(.*)<\/svg>/m, 1]

      assert moving.include?("#{drawing}<g class=\"avatar-frame\""), still.basename.to_s
      frames = moving.scan(/<g class="avatar-frame" transform="scale\(([01])\)"><path.*?<animateTransform attributeName="transform" type="scale" calcMode="discrete" dur="[\d.]+s" repeatCount="indefinite" values="([^"]+)" keyTimes="([^"]+)"\/><\/g>/)
      assert_equal moving.scan("<g ").size, frames.size
      frames.each do |initial, values, key_times|
        times = key_times.split(";").map(&:to_f)
        assert_equal initial, values.split(";").first
        assert_equal values.split(";").size, times.size
        assert_equal 0, times.first
        assert_equal times.sort.uniq, times
        assert_operator times.last, :<, 1
      end
    end
  end

  test "the top bar's sweep strip holds the rest frame and 22 sweep frames, and rests on the wordmark" do
    sweep = PIXEL_DIR.join("wordmark-sweep.svg").read
    base, frames = sweep.split('<g class="wordmark-sweep__frames">')
    wordmark = PIXEL_DIR.join("wordmark.svg").read

    assert_equal svg_size(wordmark), svg_size(sweep)
    assert_equal 23, (frame_rows(frames).max / 9) + 1
    at_rest = paint(base).merge(paint(frames).select { |(_, y), _| y < 9 })
    assert_equal paint(wordmark), at_rest
    assert_not_equal at_rest, paint(base), "the rest frame lights the shine"
  end

  private

  # Every art pixel's fill, from the run-length paths ("M<x> <y>h<w>v1h-<w>z"),
  # a later path painted over an earlier one.
  def paint(svg)
    svg.scan(/<path fill="([^"]+)" d="([^"]+)"/).each_with_object({}) do |(fill, d), pixels|
      d.scan(/M(\d+) (\d+)h(\d+)v1h-\d+z/).each do |x, y, width|
        width.to_i.times { |dx| pixels[[ x.to_i + dx, y.to_i ]] = fill }
      end
    end
  end

  def frame_rows(svg)
    svg.scan(/M\d+ (\d+)h/).flatten.map(&:to_i)
  end

  def svg_size(svg)
    svg[/viewBox="([^"]+)" width="(\d+)" height="(\d+)"/, 0]
  end

  def export(*args)
    Open3.capture2e("node", "script/pixel_art/export.mjs", *args, chdir: Rails.root.to_s)
  end

  def snapshot(dir)
    Dir.children(dir).sort.to_h do |file|
      path = File.join(dir, file)
      [ file, [ File.binread(path), File.mtime(path).to_r ] ]
    end
  end

  # [width, height] from a PNG's IHDR chunk, right after the 8-byte signature
  # and the chunk's length and type.
  def png_size(file)
    File.binread(PIXEL_DIR.join(file), 24, 16).unpack("NN")
  end
end
