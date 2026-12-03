# The lives of both sides over the shots of a duel, as SVG geometry: the start in an axis of its own, then one column per
# shot, each side's line stepping down at the start of the shot that cost it life.
class DuelLifeChart
  AXIS_WIDTH = 72
  COLUMN = 100
  HEIGHT = 184
  MARGIN = 14
  GRID_STEP = 10
  BAND_INSET = 2

  Level = Data.define(:y, :life)

  def initialize(shots, mine:, theirs:)
    @shots = shots
    @start = { mine:, theirs: }
    @top = [ mine, theirs ].max
  end

  def start(side) = @start.fetch(side)

  def width = @shots.size * COLUMN

  def view_box = "0 0 #{width} #{HEIGHT}"

  def axis_view_box = "0 0 #{AXIS_WIDTH} #{HEIGHT}"

  def start_path(side) = "M0,#{y(start(side))} H#{AXIS_WIDTH}"

  def path(side)
    steps = @shots.each_with_index.map { |shot, index| "V#{y(life_after(shot, side))} H#{(index + 1) * COLUMN}" }
    [ "M0,#{y(start(side))}", *steps ].join(" ")
  end

  def levels = (0..@top).step(GRID_STEP).map { Level.new(y: y(it), life: it) }

  def column_edges = (1...@shots.size).map { it * COLUMN }

  def band_x(index) = index * COLUMN + BAND_INSET

  def band_width = COLUMN - 2 * BAND_INSET

  private
    def life_after(shot, side) = side == :mine ? shot.mine_life : shot.theirs_life

    def y(life) = (MARGIN + (1 - life.clamp(0, @top).fdiv(@top)) * (HEIGHT - 2 * MARGIN)).round(1)
end
