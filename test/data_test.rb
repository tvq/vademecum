# frozen_string_literal: true

# The spec as one JSON document (data): what each record holds, and that no value reaches it as Ruby's own text for it.
# Run: ruby test/data_test.rb

require "minitest/autorun"
require "json"
require "tmpdir"
require_relative "../lib/vademecum"

class DataTest < Minitest::Test
  ROOT  = File.expand_path("..", __dir__)
  BOOKS = %w[campfire accounting].to_h { [it.to_sym, Vademecum.load(File.join(ROOT, "examples", it))] }.freeze
  TOP   = %w[format vademecum product areas actors externals entities actions events scenarios journeys rules limits
             settings questions status gaps covered].freeze
  Plain = Vademecum::Plain

  # A spec of its own, for what the examples do not say.
  SHOP = <<~'SPEC'
    product :shop, "a corner shop"
    actor :clerk, "somebody who sells" do
      role :junior, "a clerk who learns", because: "everybody starts so", about: :till
      role :senior, "a clerk who knows the shop", is: :junior
    end
    place :till, "where the money is" do
      accessed_by :clerk
    end
  SPEC

  def test_the_document_has_every_key_in_order
    BOOKS.each_value do |book|
      data = read(book)
      assert_equal TOP, data.keys
      assert_equal [1, Vademecum::VERSION], data.values_at("format", "vademecum")
    end
  end

  def test_every_value_is_one_json_has
    BOOKS.each_value { |book| assert_empty strangers(Vademecum::Records.new(book).to_h) }
  end

  def test_the_product_the_areas_and_the_outside_services_of_campfire
    data = read(BOOKS[:campfire])
    assert_equal({ "name" => "campfire",
                   "text" => "a self-hosted team chat; one installation serves one organization: people talk in " \
                             "rooms, and bots plug other systems into the conversation",
                   "because" => nil, "about" => [], "area" => nil,
                   "at" => { "file" => "main.rb", "line" => 1, "last_line" => 2 } }, data["product"])
    assert_equal BOOKS[:campfire].names(:area).map(&:to_s), data["areas"].map { it["name"] }
    assert_equal ["rooms", { "file" => "rooms.rb", "line" => 1, "last_line" => 1 }],
                 data["areas"].find { it["name"] == "rooms" }.values_at("area", "at")
    assert_equal %w[mail_server push_service web_page], data["externals"].map { it["name"] }
  end

  def test_an_actor_carries_its_roles_and_a_role_the_role_it_also_is
    data = read(BOOKS[:campfire])
    assert_equal({ "operator" => [], "guest" => [], "user" => [["member", nil], ["administrator", "member"], ["bot", nil]] },
                 data["actors"].to_h { |actor| [actor["name"], actor["roles"].map { it.values_at("name", "is") }] })
    clerk = shop["actors"].first
    assert_equal({ "name" => "junior", "text" => "a clerk who learns", "is" => nil,
                   "because" => "everybody starts so", "about" => ["till"], "area" => nil,
                   "at" => { "file" => "main.rb", "line" => 3, "last_line" => 3 } }, clerk["roles"].first)
    assert_equal({ "file" => "main.rb", "line" => 2, "last_line" => 5 }, clerk["at"])
  end

  def test_names_are_a_list_of_strings
    assert_equal [[], ["a"], %w[a b]], [nil, :a, %i[a b]].map { Plain.names(it) }
  end

  def test_a_condition_is_a_list_of_terms
    assert_equal [], Plain.terms(nil)
    assert_equal [{ name: "issued" }], Plain.terms(:issued)
    assert_equal [{ text: "it rains" }, { name: "own" }], Plain.terms(["it rains", :own])
    assert_equal [{ entity: "invoice", values: %w[issued paid] }, { entity: "user", values: ["active"] }],
                 Plain.terms({ invoice: %i[issued paid], user: :active })
  end

  def test_a_free_value_keeps_what_it_is
    { nil => nil, true => true, false => false, 7 => 7, 0.5 => 0.5, "seven" => "seven", 23/100r => { rational: [23, 100] },
      :days => { name: "days" }, [1r, :days] => [{ rational: [1, 1] }, { name: "days" }],
      { net: 1r, "of" => [:a] } => { "net" => { rational: [1, 1] }, "of" => [{ name: "a" }] },
      (1..2) => { ruby: "1..2" }, Float::INFINITY => { ruby: "Infinity" } }.each do |given, plain|
      plain.nil? ? assert_nil(Plain.value(given)) : assert_equal(plain, Plain.value(given))
    end
    assert_match(/\A#<Proc/, Plain.value(-> { 1 })[:ruby])
  end

  def test_a_position_is_the_file_below_the_spec_and_its_lines
    book = BOOKS[:campfire]
    assert_equal({ file: "rooms.rb", line: 3, last_line: 8 }, Vademecum::Records.new(book).position(book.intro(:room)))
  end

  private
    def read(book) = JSON.parse(book.data)

    def shop(more = "")
      Dir.mktmpdir("vademecum-data") do |dir|
        File.write(File.join(dir, "main.rb"), SHOP + more)
        read(Vademecum.load(dir))
      end
    end

    # What in a document is neither a list, a record nor a value of JSON: it would be written as its to_s.
    def strangers(value)
      case value
      when Hash  then value.keys.grep_v(Symbol).grep_v(String) + value.values.flat_map { strangers(it) }
      when Array then value.flat_map { strangers(it) }
      when nil, true, false, String, Integer, Float then []
      else [value]
      end
    end
end
