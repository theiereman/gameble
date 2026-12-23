class CardWindowComponent < ViewComponent::Base
  renders_one :stage
  renders_one :position

  def initialize(heading_id:, title: nil, number: nil, heading: :h2, closes: nil, heading_options: {}, number_options: {})
    @heading_id = heading_id
    @title = title
    @number = number
    @heading = heading
    @closes = closes
    @heading_options = heading_options
    @number_options = number_options
  end
end
