class GemCheck < ApplicationRecord
  belongs_to :lockfile_check

  enum :status, { pending: "pending", complete: "complete", failed: "failed" }, validate: true
  enum :result, { compatible: "compatible", upgrade_needed: "upgrade_needed", incompatible: "incompatible", skipped: "skipped" }, validate: { allow_nil: true }

  validates :gem_name, presence: true

  def self.create_for!(lockfile_check:, gem:)
    attributes = { locked_version: gem.version, source: gem.source }

    if gem.resolvable?
      attributes.merge!(status: "pending")
    else
      attributes.merge!(status: "complete", result: "skipped")
    end

    create_with(attributes).find_or_create_by!(lockfile_check: lockfile_check, gem_name: gem.name)
  end

  def perform!
    result = resolver.call

    if result.compatible?
      resolved_version = result.resolved_version(gem_name)

      if resolved_version && Gem::Version.new(resolved_version) > Gem::Version.new(locked_version)
        update!(
          status: "complete",
          result: "upgrade_needed",
          earliest_compatible_version: resolved_version,
          changelog_uri: fetch_changelog_uri(resolved_version)
        )
      else
        update!(status: "complete", result: "compatible")
      end
    else
      update!(status: "complete", result: "incompatible", error_message: result.error)
    end
  end

  def resolver
    DirectResolver::Subprocess.new(
      rails_version: lockfile_check.rails_release.version.to_s,
      ruby_version: lockfile_check.ruby_version,
      rubygems_version: lockfile_check.rubygems_version,
      bundler_version: lockfile_check.bundler_version,
      dependencies: { gem_name => ">= #{locked_version}" },
      promoter: :earliest
    )
  end

  private

  # The changelog_uri the gem author published in the gemspec metadata of
  # the given version, if any. Only http(s) URLs are kept, since the value
  # is rendered as a link. The link is a convenience: a RubyGems hiccup must
  # never fail (and retry) the compatibility check itself.
  def fetch_changelog_uri(version)
    uri = Gems::V2.info(gem_name, version)["changelog_uri"].to_s.strip
    parsed = URI.parse(uri)
    uri if parsed.is_a?(URI::HTTP) && parsed.host.present?
  rescue StandardError => error
    Rails.logger.warn("Could not fetch changelog_uri for #{gem_name} #{version}: #{error.class}: #{error.message}")
    nil
  end
end
