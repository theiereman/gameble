module Game
  # Mixed into the variant of an operation that a handler calls: it writes the same rows and publishes nothing,
  # and the outer event's own subscribers read what it left.
  module Silent
    private

    def publish(event, stream_name:) = Success(event)
  end
end
