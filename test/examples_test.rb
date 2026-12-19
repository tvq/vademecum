# frozen_string_literal: true

# The examples: each one loads, and the drawn documents that sit next to the specs are the ones the tool draws today.
# Run: ruby test/examples_test.rb

require "minitest/autorun"
require_relative "../lib/vademecum"

class ExamplesTest < Minitest::Test
  EXAMPLES = File.expand_path("../examples", __dir__)
  NAMES    = Dir.children(EXAMPLES).select { File.directory?(File.join(EXAMPLES, it)) }.sort.freeze

  def test_every_example_loads
    assert_equal %w[accounting campfire], NAMES
    NAMES.each { assert_kind_of Vademecum::Book, book(it) }
  end

  def test_the_drawn_documents_are_current
    NAMES.each do |name|
      drawn = File.join(EXAMPLES, name, "DIAGRAMS.md")
      assert_equal book(name).draw.strip, File.read(drawn, encoding: Encoding::UTF_8).strip,
                   "#{name}: draw it again (see AGENTS.md)"
    end
  end

  private
    def book(name) = (@books ||= {})[name] ||= Vademecum.load(File.join(EXAMPLES, name))
end
