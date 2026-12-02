module Game
  class AnnounceReorganisation < ApplicationOperation
    def call
      transaction do
        step not_yet_announced
        step publish(ServicesReorganised.new, stream_name: ServicesReorganised::STREAM)
      end
    end

    private

    def not_yet_announced
      FeedEntry.reorganised? ? Failure(:already_announced) : Success()
    end
  end
end
