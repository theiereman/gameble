# The steps of the season duel tutorial, each drawn with the board's own cards and slots.
class SeasonTutorial
  SCENES = %w[lead cards strike edges families shrink].freeze

  Face = Data.define(:token, :family, :rarity, :cost, :attack, :defence, :power, :title, :image_url, :printed)
  Cell = Data.define(:face, :defence, :mark, :kind)

  def self.face(token, cost: 0)
    card = Game::SeasonDuels.token(token)
    Face.new(token:, family: card.family, rarity: card.rarity, cost:, attack: card.attack, defence: card.defence, power: nil, title: nil, image_url: nil, printed: nil)
  end

  def scenes = SCENES

  def lead = figures[:goal] * 13 / 20

  def shrunk_goal = figures[:goal] - 3 * figures[:step]

  def sample = self.class.face(:titan, cost: 3)

  def strike
    {
      theirs: [ hurt(:companion, by: :regiment), empty ],
      mine: [ hurt(:regiment, by: :companion), scoring(:titan) ]
    }
  end

  def openings = Game::SeasonDuels.slot_openings

  def families = Game::SeasonDuels.families

  def figures = { goal: Game::SeasonDuels.goal, first: Game::SeasonDuels.energy.first, most: Game::SeasonDuels.energy.last, limit: Game::SeasonDuels.turn_limit,
    step: Game::SeasonDuels.goal_step }

  private
    def hurt(token, by:)
      face = self.class.face(token)
      blow = self.class.face(by).attack
      Cell.new(face:, defence: face.defence - blow, mark: "\u2212#{blow}", kind: :hit)
    end

    def scoring(token)
      face = self.class.face(token)
      Cell.new(face:, defence: face.defence, mark: "+#{face.attack}", kind: :points)
    end

    def empty = Cell.new(face: nil, defence: nil, mark: nil, kind: nil)
end
