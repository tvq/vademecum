# frozen_string_literal: true

# What the answers say in words, where no other test reads it: where an entity starts, who sets a setting, all that
# a statement says in `about` on its name, what the product's overview lists, and the story of a scenario and `who`.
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
  # The clerk wraps orders: scenarios and a journey, what happens by itself and what is said and asked on the way, what
  # is said about the shop.
  WRAP = <<~RUBY
    place :counter, "where the clerk works" do
      accessed_by :clerk
    end
    define :receipt, "what proves a payment", in: :counter, of: [:buyer, :clerk]
    action :wrap, "to wrap an order", changes: :order, by: :clerk do
      never if: :gift, because: "a gift comes wrapped already"
      never unless: "the paper is in stock", about: :wrapping
      never unless: [:paid, "the till is open"]
      effect "the buyer is told", about: :buyer
    end
    action :refund, "to give the money back", changes: :order, because: "a buyer may change their mind" do
      allow :clerk, if: :paid, because: "only money that came in goes back"
      allow :buyer, if: "the order did not arrive", about: :receipt
    end
    event :pickup_reminder, "a day before the order is picked up", on: :order do
      effect "the buyer is reminded"
    end
    event :receipt_printed, "the till prints a receipt", creates: :receipt
    scenario :buy, :buyer, "to get what they chose" do
      step :buyer, :pay, because: "first money"
      step :clerk, :wrap
    end
    scenario :rewrap, :clerk, "to wrap an order again" do
      step :clerk, :wrap, if: :paid
    end
    scenario :return_order, :buyer, "to get the money back" do
      step :buyer, :refund
    end
    scenario :get_it_wrapped, :buyer, "to have an order wrapped" do
      step :clerk, :wrap
    end
    journey :visit, :buyer, "to shop and take it home wrapped", through: %i[buy rewrap],
            because: "a buyer likes to see it wrapped"
    rule :one_paper, "one order is wrapped in one paper", about: :order, source: "the shop's handbook"
    rule :tax, "the tax goes back with the money", about: :refund, source: [:tax_act, "the shop's handbook"]
    limit :wrap_time, "time to wrap one order", 1, :minutes, about: :wrap
    limit :refunds, "refunds for one buyer", 3, :requests, per: [1, :days], about: :refund,
          because: "refunds cost the shop"
    limit :lookups, "orders a clerk looks up at once", 1, :queries, about: :clerk
    limit :breaks, "breaks of a clerk", 0.5r, :hours, per: [1r, :days], about: :clerk
    rule :open_daily, "the shop opens every day", about: :shop
    question "Which paper do we use?", about: :wrap
    question "Do buyers pay ahead?", about: :buyer
    question "May a clerk wrap their own order?", about: :clerk
    question "When is an order a gift?", about: :gift
    question "Is the buyer reminded by a text message?", about: :pickup_reminder
    question "Is a receipt printed for a refund?", about: :receipt_printed
    question "How long is a receipt kept?", about: :receipt
    question "Do we deliver?", about: :shop
    question "Who are our buyers?"
  RUBY
  # A journey for :buyer through a scenario whose hero is somebody else.
  JOURNEY = <<~RUBY
    actor :vip, "a buyer the shop knows well"
    action :wrap, "to wrap an order", changes: :order, by: :clerk
    event :pickup_reminder, "a day before the order is picked up", on: :order do
      effect "the buyer is reminded"
    end
    scenario :vip_wrap, :vip, "to get an order wrapped" do
      step :clerk, :wrap
    end
    journey :visit, :buyer, "to have an order wrapped", through: [:vip_wrap]
    limit :visits, "visits of one buyer", 3, :requests, per: [1, :days], about: :buyer
    question "Do buyers come back?", about: :buyer
    question "Is the reminder sent by text?", about: :pickup_reminder
  RUBY
  PACKING = <<~RUBY
    area :packing, "how orders are packed"
    effect :wrap, "the paper is counted", changes: :order, to: :festive, because: "paper costs money"
    effect :refund, "the receipt is voided", deletes: :receipt
  RUBY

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
    # A list under unless: is one exception: its conditions hold together.
    assert_equal "#{FIRST}; :festive (if it is bought at the counter, unless :order is :paid and it is sent abroad)",
                 starts(%(  starts_as :festive, if: "it is bought at the counter", ) +
                        %(unless: [:paid, "it is sent abroad"]\n))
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

  # about NAME says no less than the statement: a limit's number (in words), unit and per:, a rule's source:, every
  # about: and because:, the hero of a scenario and the scenarios of a journey right after the sentence, where a thing
  # lives and whose it is.
  def test_about_says_all_that_the_statement_says
    spec = wrapped
    assert_includes spec.about(:wrap_time), "  time to wrap one order\n  amount: 1 minute\n  about: :wrap"
    assert_includes spec.about(:refunds), "  amount: 3 requests per 1 day\n  about: :refund\n" \
                                          "  because: refunds cost the shop"
    assert_includes spec.about(:lookups), "  amount: 1 query\n"
    assert_includes spec.about(:breaks), "  amount: 0.5 hours per 1 day\n"
    assert_includes spec.about(:one_paper), "  source: the shop's handbook\n  about: :order"
    assert_includes spec.about(:tax), "  source: :tax_act, the shop's handbook\n"
    assert_includes spec.about(:buy), "  to get what they chose\n  as :buyer\n" +
                                      %(    step :buyer, :pay, because: "first money")
    assert_includes spec.about(:visit), "  to shop and take it home wrapped\n  as :buyer; scenarios: :buy, :rewrap\n" \
                                        "  because: a buyer likes to see it wrapped"
    assert_includes spec.about(:receipt), "Where it lives (in:): :counter\nWhose it is (of:): :buyer or :clerk\n"
    assert_includes spec.about(:refund), "  to give the money back\n  because: a buyer may change their mind\n" \
                                         "  changes :order\nWho may:\n"
    assert_equal 1, spec.about(:refund).scan("a buyer may change their mind").size
  end

  # An effect that another area adds to an action is quoted whole, as the effects in the action's block are.
  def test_about_an_action_quotes_whole_the_effects_from_other_areas
    assert_includes wrapped.about(:wrap), "Effects added in other areas:\n" +
                                          %(    [area :packing] effect :wrap, "the paper is counted", ) +
                                          %(changes: :order, to: :festive, because: "paper costs money") +
                                          "   (packing.rb:2)"
  end

  # The overview of the product lists what is said and asked about the product, and the questions without about:.
  def test_the_product_shows_what_is_said_about_it_and_the_questions_without_about
    product = wrapped.about(:shop)
    assert_includes product, "Rules, limits and questions about :shop:\n" +
                             %(    rule :open_daily, "the shop opens every day", about: :shop   ) +
                             "(#{at "rule :open_daily"})\n" +
                             %(    question "Do we deliver?", about: :shop   (#{at "Do we deliver"})\n)
    assert_includes product, "Questions without about:\n" +
                             %(    question "Who are our buyers?"   (#{at "Who are our buyers"})\n)
  end

  # Each line of a step says why and about what, where its statement does: the step, when, never and then. A step
  # taken for one state leaves out a never said only for another. A journey tells the steps of its scenarios the same
  # way.
  def test_a_scenario_tells_each_step_with_when_never_and_then
    spec = wrapped
    story = spec.scenario(:buy)
    assert_includes story, "Story: as :buyer (somebody who buys) I want to get what they chose.\nSteps:\n"
    assert_includes story, <<~TEXT
      1. :buyer :pay: to pay; changes :order from :open to :paid; because first money
           when: no conditions
      2. :clerk :wrap: to wrap an order; changes :order
           when: no conditions
           never: if :order is :gift; because a gift comes wrapped already
           never: unless the paper is in stock; about :wrapping
           never: unless :order is :paid and the till is open
           then: the buyer is told; about :buyer
           then: the paper is counted; because paper costs money
      Events along the way (1):
    TEXT
    assert_includes spec.scenario(:return_order), "1. :buyer :refund: to give the money back; changes :order\n" \
                                                  "     when: if the order did not arrive; about :receipt\n"
    assert_includes spec.scenario(:rewrap), "1. :clerk :wrap (:paid): to wrap an order; changes :order\n" \
                                            "     when: no conditions\n" \
                                            "     never: unless the paper is in stock; about :wrapping\n" \
                                            "     never: unless :order is :paid and the till is open\n" \
                                            "     then: the buyer is told; about :buyer\n"
    trip = spec.scenario(:visit)
    assert_includes trip, "\n        never: if :order is :gift; because a gift comes wrapped already\n"
    assert_equal 2, trip.scan("never: unless the paper is in stock").size
    assert_equal 1, trip.scan("never: if :order is :gift").size
  end

  # Under unless: a list means all its conditions at once, so it is one exception and is said as one ("unless … and …").
  # A step leaves out an allow, a never or an effect for its unless: only when the step chose every condition of it,
  # and a sentence is never chosen.
  def test_a_step_leaves_out_what_holds_except_when_only_if_it_chose_every_condition
    spec = book("", <<~RUBY)
      action :hand_over, "to hand an order over", changes: :order do
        allow :clerk, unless: [:paid, "the buyer has the receipt"]
        allow :clerk, unless: :paid
        never unless: [:paid, "the till is open"]
        never unless: :paid
        effect "the buyer signs", unless: [:paid, "the buyer has the receipt"]
        effect "the buyer pays at the door", unless: :paid
      end
      scenario :deliver, :clerk, "to deliver a paid order" do
        step :clerk, :hand_over, if: :paid
      end
    RUBY
    story = spec.scenario(:deliver).lines(chomp: true)
    assert_includes story, "     when: unless :order is :paid and the buyer has the receipt"
    assert_includes story, "     never: unless :order is :paid and the till is open"
    assert_includes story, "     then: the buyer signs (unless :order is :paid and the buyer has the receipt)"
    refute_includes story, "     when: unless :order is :paid"
    refute_includes story, "     never: unless :order is :paid"
    refute_includes story, "     then: the buyer pays at the door (unless :order is :paid)"
    # The short line in about ENTITY writes what stands under unless: once, as the spec has it.
    assert_includes spec.about(:order), ":hand_over (:clerk unless [:paid, \"the buyer has the receipt\"] | " \
                                        ":clerk unless :paid)"
  end

  # A condition on other things ({ till: :running, shelf: :free }) is one condition whose parts hold together: under
  # unless: it is one exception. allow, never and effect lines say it the same way.
  def test_a_condition_on_several_other_things_is_one_condition
    spec = book("", <<~RUBY)
      define :till, "the shop's till" do
        states running: "it takes money", closed: "it is closed"
      end
      define :shelf, "where wrapped orders wait" do
        states free: "it has room", full: "it has no room"
      end
      action :hand_over, "to hand an order over", changes: :order do
        allow :clerk, if: { till: :running, shelf: :free }
        never unless: { till: :running, shelf: :free }
        effect "the buyer is told", unless: { till: :running, shelf: :free }
      end
      scenario :deliver, :clerk, "to deliver an order" do
        step :clerk, :hand_over
      end
    RUBY
    assert_includes spec.who(:hand_over), "  :clerk  if :till is :running and :shelf is :free   "
    assert_includes spec.who(:hand_over), "  never  unless :till is :running and :shelf is :free   "
    assert_includes spec.scenario(:deliver), "     then: the buyer is told " \
                                             "(unless :till is :running and :shelf is :free)"
  end

  # A journey touches its own hero, also when none of its scenarios has that hero; its events, rules and questions
  # along the way are those of the whole way.
  def test_a_journey_touches_its_own_hero
    trip = book("", JOURNEY).scenario(:visit)
    visits = %(limit :visits, "visits of one buyer", 3, :requests, per: [1, :days], about: :buyer)
    assert_includes trip, <<~TEXT.chomp
      Events along the way (1):
         :pickup_reminder: a day before the order is picked up; acts on :order
           then: the buyer is reminded
      Rules and limits along the way (1):
          #{visits}   (#{at "limit :visits", JOURNEY})
      Questions along the way (2):
          Do buyers come back?   (#{at "come back", JOURNEY})
          Is the reminder sent by text?   (#{at "by text", JOURNEY})
    TEXT
  end

  # Along the way: what happens by itself to a thing the story touches, and what is said and asked about the hero,
  # whoever takes a step, a state of a touched thing or such an event. Last, how many questions are about the whole.
  def test_along_the_way_stand_the_events_rules_and_questions_of_all_that_the_story_touches
    story = wrapped.scenario(:buy)
    assert_includes story, <<~TEXT
      Events along the way (1):
         :pickup_reminder: a day before the order is picked up; acts on :order
           then: the buyer is reminded
      Rules and limits along the way (4):
    TEXT
    refute_includes story, "receipt_printed"   # it creates a receipt, and this story touches no receipt
    assert_includes story, "Questions along the way (5):\n" \
                           "    Which paper do we use?   (#{at "Which paper"})\n" \
                           "    Do buyers pay ahead?   (#{at "pay ahead"})\n" \
                           "    May a clerk wrap their own order?   (#{at "own order"})\n" \
                           "    When is an order a gift?   (#{at "a gift?"})\n" \
                           "    Is the buyer reminded by a text message?   (#{at "text message"})\n" \
                           "Questions about the whole product (2): vademecum about shop"
    assert story.end_with?("Questions about the whole product (2): vademecum about shop")
    assert_includes wrapped.scenario(:get_it_wrapped), "    Do buyers pay ahead?   (#{at "pay ahead"})\n"   # the hero
    back = wrapped.scenario(:return_order)   # only an effect from another area deletes a receipt on the way
    assert_includes back, "     then: the receipt is voided\n"
    refute_includes back, "receipt_printed"
    refute_includes back, "How long is a receipt kept?"
    refute_includes back, "Is a receipt printed for a refund?"
    alone = book("", %(scenario :pay_up, :buyer, "to pay" do\n  step :buyer, :pay\nend\n)).scenario(:pay_up)
    assert alone.end_with?("Questions along the way (0):"), alone
  end

  # A statement is quoted as the spec writes it, also the numbers in a list.
  def test_a_quoted_statement_writes_the_numbers_in_a_list_as_the_spec_does
    assert_equal %([1r, [0.5r, :days], "a", {user: :active}]),
                 Vademecum.literal([1r, [0.5r, :days], "a", { user: :active }])
    assert_includes wrapped.scenario(:buy), %(    limit :breaks, "breaks of a clerk", 0.5r, :hours, ) +
                                            %(per: [1r, :days], about: :clerk   (#{at "limit :breaks"})\n)
  end

  # who: every possibility with its conditions and its reason, then every never, then that nobody else may.
  def test_who_says_every_possibility_and_every_never_with_its_reason
    spec = wrapped
    assert_includes spec.who(:wrap), "  changes :order\nWho may:\n  :clerk  no conditions   (#{at "action :wrap"})\n" \
                                     "Never (wins over every by: and allow):\n" \
                                     "  never  if :order is :gift; because a gift comes wrapped already   " \
                                     "(#{at "never if: :gift"})\n" \
                                     "  never  unless the paper is in stock; about :wrapping   " \
                                     "(#{at "the paper is in stock"})\n" \
                                     "  never  unless :order is :paid and the till is open   " \
                                     "(#{at "the till is open"})\n" \
                                     "Nobody else: whoever by: or allow does not name is not allowed."
    assert_includes spec.who(:refund), "Who may:\n" \
                                       "  :clerk  if :order is :paid; because only money that came in goes back   " \
                                       "(#{at "allow :clerk"})\n" \
                                       "  :buyer  if the order did not arrive; about :receipt   " \
                                       "(#{at "allow :buyer"})\nNobody else"
  end

  # may: the same reasons, on the rows of the actor and in its nevers.
  def test_may_says_the_reason_of_each_row
    assert_includes wrapped.may(:buyer), "  :refund  changes :order; if the order did not arrive; about :receipt   " \
                                         "(#{at "allow :buyer"})"
    assert_includes wrapped.may(:clerk), "  :wrap  unless the paper is in stock; about :wrapping   " \
                                         "(#{at "the paper is in stock"})"
  end

  private
    def starts(order = "", after = "") = book(order, after).about(:order).lines(chomp: true).grep(/\AStarts as/).first

    def wrapped = @wrapped ||= book("", WRAP, "packing.rb": PACKING)

    # Where a line of SHOP and what follows it (WRAP unless said) stands in main.rb.
    def at(fragment, after = WRAP)
      "main.rb:#{(SHOP.sub("  # order\n", "") + after).lines.index { it.include?(fragment) } + 1}"
    end

    def book(order, after, **more)
      Dir.mktmpdir("vademecum-answers") do |dir|
        File.write(File.join(dir, "main.rb"), SHOP.sub("  # order\n", order) + after)
        more.each { |name, text| File.write(File.join(dir, name.to_s), text) }
        Vademecum.load(dir)
      end
    end
end
