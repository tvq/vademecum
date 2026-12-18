# frozen_string_literal: true

# The spec code the guides and the README show. Every fenced ruby block in docs/starting.md that is a whole spec (its
# first statement is product) loads on its own and holds together; every fenced ruby block in docs/building.md is a new
# feature for the choir of starting.md and loads on top of its second spec; the ruby block of README.md, which it says
# loads when saved alone, does. So no guide shows code the tool would refuse.
# Run: ruby test/docs_test.rb   (TMPDIR decides where the copies go)

require "minitest/autorun"
require "tmpdir"
require_relative "../lib/vademecum"

class DocsTest < Minitest::Test
  STARTING = File.expand_path("../docs/starting.md", __dir__)
  BUILDING = File.expand_path("../docs/building.md", __dir__)
  README   = File.expand_path("../README.md", __dir__)

  def test_starting_shows_the_spec_before_and_after_the_first_slice
    assert_path_exists STARTING
    assert_operator specs.size, :>=, 2, "the worked example: a whole spec after the first conversation and after " \
                                        "the first slice"
  end

  def test_every_whole_spec_in_starting_loads
    specs.each.with_index(1) do |source, number|
      assert_loads({ "main.rb" => source }, "whole spec #{number} in docs/starting.md")
    end
  end

  def test_every_feature_in_building_loads_on_top_of_the_choir
    assert_operator features.size, :>=, 1, "the example of a new feature in docs/building.md"
    features.each.with_index(1) do |source, number|
      assert_loads({ "main.rb" => specs.fetch(1), "feature.rb" => source },
                   "example #{number} in docs/building.md, on top of the second whole spec of docs/starting.md")
    end
  end

  def test_the_spec_in_the_readme_loads_on_its_own
    readme = blocks(README)
    assert_equal 1, readme.size, "the shortened spec of examples/accounting in README.md"
    assert_loads({ "main.rb" => readme.first }, "the spec in README.md")
  end

  private
    def blocks(guide) = File.read(guide).scan(/^```ruby\n(.*?)^```$/m).flatten
    def specs         = blocks(STARTING).select { whole?(it) }
    def features      = blocks(BUILDING).reject { whole?(it) }

    def whole?(block) = block.lines.map(&:strip).reject { it.empty? || it.start_with?("#") }.first.to_s
                             .start_with?("product ")

    def assert_loads(files, what)
      Dir.mktmpdir("vademecum-docs") do |dir|
        files.each { |name, source| File.write(File.join(dir, name), source) }
        assert_kind_of Vademecum::Book, Vademecum.load(dir)
      rescue Vademecum::Error => error
        flunk "#{what}: #{error.message}"
      end
    end
end
