# frozen_string_literal: true

# What `about` says in words, where no other test reads it: where an entity starts, and who sets a setting.
# Run: ruby test/answers_test.rb   (TMPDIR decides where the files go)

require "minitest/autorun"
require "tmpdir"
require_relative "../lib/vademecum"

class AnswersTest < Minitest::Test
  SHOP = <<~RUBY
    product :shop, "a shop"
    actor :buyer, "somebody who buys"
    actor :clerk, "somebody who sells"
    define :order, "what was bought" do
      states :open, :paid, :gift
      states :wrapping, "how it is packed", plain: "in a box", festive: "in paper"
      # order
    end
    action :pay, "to pay", changes: :order, from: :open, to: :paid, by: :buyer
  RUBY
  FIRST = "Starts as: :open; :plain (feature :wrapping)"

  def test_an_entity_starts_as_the_first_of_each_list
    assert_equal FIRST, starts
  end

  # With a condition a starts_as is one more start, also when it names the first of its list.
  def test_a_starts_as_with_a_condition_is_one_more_start
    assert_equal "#{FIRST}; :paid (if it is bought at the counter)",
                 starts(%(  starts_as :paid, if: "it is bought at the counter"\n))
    assert_equal "#{FIRST}; :festive (unless it is sent abroad)",
                 starts(%(  starts_as :festive, unless: "it is sent abroad"\n))
    assert_equal "#{FIRST}; :open (if it is bought at the counter)",
                 starts(%(  starts_as :open, if: "it is bought at the counter"\n))
  end

  # Without a condition a starts_as names the initial one of its list, in place of the first one listed.
  def test_a_starts_as_without_a_condition_names_the_initial_one
    assert_equal "Starts as: :paid; :plain (feature :wrapping)", starts("  starts_as :paid\n")
    assert_equal "Starts as: :open; :festive (feature :wrapping)", starts("  starts_as :festive\n")
    assert_equal "Starts as: :paid; :plain (feature :wrapping)", starts("  starts_as :paid, if: []\n")
    assert_equal FIRST, starts("  starts_as :open\n  starts_as :plain\n")
    assert_equal "Starts as: :gift; :festive (feature :wrapping); :open (if it is bought at the counter)",
                 starts(%(  starts_as :gift\n  starts_as :open, if: "it is bought at the counter"\n) +
                        "  starts_as :festive\n")
  end

  # With creates:, if: says what the new thing is, in the header or on one allow line. Only what differs from the
  # initial one of a list is another start.
  def test_what_an_action_creates_the_thing_as_is_a_start
    give = <<~RUBY
      action :give, "to order as a gift", creates: :order do
        allow :buyer, if: :gift
        allow :clerk
      end
      action :order_wrapped, "to order in paper", creates: :order, by: :buyer, if: :festive
      action :place, "to place an order", creates: :order, by: :buyer, if: [:open, "the shop is open"]
      action :order_boxed, "to order in a box", creates: :order, by: :buyer, if: :plain
    RUBY
    assert_equal "#{FIRST}; :gift (:give may create it so); :festive (:order_wrapped may create it so)",
                 starts("", give)
    assert_equal "Starts as: :gift; :festive (feature :wrapping); :open (:place may create it so); " \
                 ":plain (:order_boxed may create it so)", starts("  starts_as :gift\n  starts_as :festive\n", give)
  end

  # Not a start: what is created is another thing; the condition stands under unless:, on a never or on an effect.
  def test_only_if_on_who_creates_this_thing_says_what_it_starts_as
    other = <<~RUBY
      define :parcel, "what is sent" do
        states :packed, :gift
      end
      action :pack, "to pack a parcel", creates: :parcel, by: :clerk, if: :gift
      action :order_unpaid, "to order on account", creates: :order, by: :buyer, unless: :paid
      action :reorder, "to order the same again", creates: :order, by: :buyer do
        never if: :gift, because: "a gift is chosen each time"
        effect "the shop is told", if: :festive
      end
    RUBY
    assert_equal FIRST, starts("", other)
  end

  def test_a_setting_that_nobody_is_said_to_set
    spec = book("", %(setting :gift_wrap, "whether gifts are wrapped", default: false\n) +
                    %(setting :counter_sale, "whether the shop sells at the counter", by: :clerk\n) +
                    %(setting :opening_hours, "when the shop is open", by: %i[clerk buyer], default: "all day"\n) +
                    %(setting :returns, "whether an order can be sent back", by: []\n))
    assert_includes spec.about(:gift_wrap), "  set by: not stated; default: false"
    assert_includes spec.about(:counter_sale), "  set by: :clerk; default: not stated"
    assert_includes spec.about(:opening_hours), %(  set by: :clerk, :buyer; default: "all day")
    assert_includes spec.about(:returns), "  set by: not stated; default: not stated"
  end

  private
    def starts(order = "", after = "") = book(order, after).about(:order).lines(chomp: true).grep(/\AStarts as/).first

    def book(order, after)
      Dir.mktmpdir("vademecum-answers") do |dir|
        File.write(File.join(dir, "main.rb"), SHOP.sub("  # order\n", order) + after)
        Vademecum.load(dir)
      end
    end
end
