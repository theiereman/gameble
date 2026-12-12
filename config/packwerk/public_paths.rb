require "packwerk/privacy/package"

# packwerk-extensions reads one public folder per package; a domain's API is three: queries, operations and events.
module PublicPaths
  attr_writer :extra_public_paths

  def public_path?(path)
    super || extra_public_paths.any? { path.start_with?(it) }
  end

  def extra_public_paths = @extra_public_paths || []
end

module PublicPathsFactory
  def from(package)
    super.tap do |privacy_package|
      privacy_package.extra_public_paths = Array(package.config.dig("metadata", "public_paths")).map { File.join(package.name, it, "") }
    end
  end
end

Packwerk::Privacy::Package.prepend(PublicPaths)
Packwerk::Privacy::Package.singleton_class.prepend(PublicPathsFactory)
