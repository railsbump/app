class AddChangelogUriToGemChecks < ActiveRecord::Migration[8.0]
  def change
    add_column :gem_checks, :changelog_uri, :string
  end
end
