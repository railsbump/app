require "rails_helper"

RSpec.describe "gem_checks/_gem_check", type: :view do
  def render_gem_check(**attributes)
    gem_check = FactoryBot.build_stubbed(:gem_check, gem_name: "puma", locked_version: "6.0.0", status: "complete", **attributes)
    render partial: "gem_checks/gem_check", locals: { gem_check: gem_check }
    Nokogiri::HTML.fragment(rendered)
  end

  def changelog_links(html)
    html.css("a").select { |a| a.text.strip == "Changelog" }
  end

  it "links to the changelog next to the earliest compatible version when one is known" do
    html = render_gem_check(
      result: "upgrade_needed",
      earliest_compatible_version: "6.4.0",
      changelog_uri: "https://github.com/puma/puma/blob/master/History.md"
    )

    expect(html.text).to include("6.4.0")
    link = changelog_links(html).sole
    expect(link["href"]).to eq("https://github.com/puma/puma/blob/master/History.md")
    expect(link["target"]).to eq("_blank")
    expect(link["rel"]).to eq("noopener noreferrer")
  end

  it "shows only the earliest compatible version when the gem publishes no changelog" do
    html = render_gem_check(result: "upgrade_needed", earliest_compatible_version: "6.4.0", changelog_uri: nil)

    expect(html.text).to include("6.4.0")
    expect(changelog_links(html)).to be_empty
  end

  it "does not link a changelog for a compatible gem" do
    html = render_gem_check(result: "compatible")

    expect(changelog_links(html)).to be_empty
  end
end
