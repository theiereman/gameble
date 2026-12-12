module Steam
  module ImageSources
    SOURCES = %w[https://*.steamstatic.com].freeze

    def self.call = SOURCES
  end
end
