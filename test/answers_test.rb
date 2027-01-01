# frozen_string_literal: true

# What the answers say in words, where no other test reads it: where an entity starts, who sets a setting, all that
# a statement says in `about` on its name, what the product's overview lists, and the story of a scenario and `who`.
# Run: ruby test/answers_test.rb   (TMPDIR decides where the files go)

require "json"
require "minitest/autorun"
require "open3"
require "rbconfig"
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
  # Scenarios the system does not do yet: one in progress, one draft, and a journey through the draft. The questions
  # stand in the spec in the opposite order of the one in which they hold work up: one about nothing named, one about
  # the product, one along the way of a scenario that is done, one along the way of the draft, one about two names
  # along both ways, one about a rule along the way of the scenario in progress, one about its action.
  MARKED = <<~RUBY
    define :voucher, "a voucher for a buyer who comes back" do
      states :draft, :issued, :spent
    end
    action :wrap, "to wrap an order", changes: :order, by: :clerk
    action :give_voucher, "to give a voucher", creates: :voucher, by: :clerk
    rule :one_paper, "one order is wrapped in one paper", about: :wrap
    scenario :buy, :buyer, "to get what they chose" do
      step :buyer, :pay
    end
    scenario :get_it_wrapped, :buyer, "to have an order wrapped", status: :in_progress do
      step :clerk, :wrap
    end
    scenario :hand_out_vouchers, :clerk, "to thank buyers who come back", status: :draft do
      step :clerk, :give_voucher
    end
    journey :visit, :buyer, "to shop and take a voucher home", through: %i[buy hand_out_vouchers]
    setting :new_vouchers, "what a new voucher is", by: :clerk, default: :draft
    question "Who are our buyers?"
    question "Do we deliver?", about: :shop
    question "Do buyers pay ahead?", about: :pay
    question "How long is a voucher good for?", about: :voucher
    question "May a clerk wrap an order or give a voucher to themselves?", about: %i[wrap give_voucher]
    question "Is the paper recycled?", about: :one_paper
    question "Which paper do we use?", about: :wrap
  RUBY
  # The same, with answers on some of the questions: two assumed (one along the way of the scenario in progress, one
  # along no marked scenario) and three recommended (one along the way of the draft, two along that of the scenario in
  # progress, one of them about a state nothing leads to), each but two with why; and a because: on a question with
  # neither.
  PAPER = "the brown paper from the roll behind the counter for every order, and the festive paper only when the " \
          "buyer asks for it"   # long enough for cases to wrap it
  ASKED = MARKED
    .sub('recycled?", about: :one_paper', '\0, assumed: "yes", because: "the shop buys no other"')
    .sub('use?", about: :wrap', %(\\0, recommended: "#{PAPER}", because: "the clerks wrap in it now"))
    .sub('good for?", about: :voucher', 'good for?", about: :voucher, recommended: "a year"')
    .sub('ahead?", about: :pay', 'ahead?", about: :pay, assumed: "no: they pay when they collect"')
    .sub('"Who are our buyers?"', '"Who are our buyers?", because: "nobody has looked"') +
    %(question "When is an order a gift?", about: :gift, recommended: "when the buyer says so",\n) +
    %(         because: "only the buyer knows"\n)
  IN_PROGRESS = "status: :in_progress — agreed, the owner said to build it; the system does not do it yet."
  DRAFT = "status: :draft — not agreed with the owner yet; the system does not do it."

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
                    %(setting :returns, "whether an order can be sent back"\n))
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
    # The short line in about ENTITY says the conditions in the words of who.
    assert_includes spec.about(:order), ":hand_over (:clerk unless :order is :paid and the buyer has the receipt | " \
                                        ":clerk unless :order is :paid)"
  end

  # Under Who changes it a possibility reads as who says it, word for word, only without the gate of the place, which
  # stands on a line of its own.
  def test_who_does_what_to_a_thing_reads_as_who_says_it
    spec = book("  flag :late, \"late\"\n", <<~RUBY)
      setting :credit, "pay later"
      define :box, "a box" do
        kinds :big, :small
      end
      action :alter, "to alter", changes: :order, by: [:buyer, :clerk], if: [{ box: [:big, :small] }, :late, :credit, "it rains"],
             unless: [:paid, { box: :big }]
      action :make, "to make", creates: :order do
        allow :buyer, if: :late
        allow :clerk
      end
    RUBY
    said = "if :box is :big or :small; if :order is :late; if the setting :credit is on; if it rains; " \
           "unless :order is :paid and :box is :big"
    assert_includes spec.who(:alter), "  #{said}   ("
    assert_includes spec.about(:order), "Who changes it: :pay (:buyer); :alter (:buyer :clerk #{said})\n"
    assert_includes spec.about(:order), "Who creates it: :make (:buyer if the new :order is :late | :clerk)\n"
    refute_includes wrapped.about(:receipt), "only if they belong"
  end

  # also_outside: takes a possibility out of the gate, which about says on a line of its own (Access:): the possibility
  # says so, in the words of who.
  def test_about_says_which_possibility_goes_past_the_gate
    spec = alone(<<~RUBY)
      product :hotel, "a hotel"
      actor :guest, "a guest"
      actor :porter, "a porter"
      place :hall, "a hall" do
        accessed_by :porter
        flag :shut, "shut"
      end
      define :bag, "a bag", in: :hall
      action :lift, "to lift", changes: :bag do
        allow :porter
        allow :guest, if: "they paid", also_outside: true
      end
      action :see, "to see", reads: :bag, by: :guest, also_outside: true
      action :clean, "to clean", changes: :hall, by: :porter, unless: :shut
    RUBY
    outside = "also if they do not belong to :hall"
    assert_includes spec.who(:lift), "  if they paid; #{outside}   ("
    about = spec.about(:bag)
    assert_includes about, "Who changes it: :lift (:porter | :guest if they paid; #{outside})\n"
    assert_includes about, "Who reads it: :see (:guest #{outside})\n"
    assert_includes about, "Access: only those who belong to :hall"
    refute_includes spec.about(:hall), outside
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

  # Where one of the things said at once is a choice, a comma ends the choice before "and": "a is x or y, and b is z",
  # which reads one way. The same in every answer; without a choice there is no comma.
  def test_a_choice_among_conditions_ends_with_a_comma
    spec = book("", <<~RUBY)
      define :till, "the shop's till" do
        states :running, :slow, :closed
      end
      define :shelf, "where wrapped orders wait" do
        states :free, :half, :full
      end
      action :hand_over, "to hand an order over", changes: :order do
        allow :clerk, if: { till: [:running, :slow], shelf: :free }
        never unless: [{ shelf: [:free, :half] }, :paid]
        effect "the buyer is told", if: { shelf: :free, till: [:running, :slow] }
        effect "it is noted", if: { shelf: [:free], till: :slow }
      end
      action :call_back, "to call an order back", changes: :order, by: :clerk, if: [{ till: [:running, :slow] }, :paid]
      scenario :deliver, :clerk, "to deliver an order" do
        step :clerk, :hand_over
      end
    RUBY
    one, two = "if :till is :running or :slow, and :shelf is :free", "unless :shelf is :free or :half, and :order is :paid"
    assert_includes spec.who(:hand_over), "  :clerk  #{one}   "
    assert_includes spec.who(:hand_over), "  never  #{two}   "
    story = spec.scenario(:deliver)
    ["when: #{one}", "never: #{two}", "then: the buyer is told (if :shelf is :free, and :till is :running or :slow)",
     "then: it is noted (if :shelf is :free and :till is :slow)"].each { assert_includes story, it }
    assert_includes spec.may(:clerk), one
    # The permission cases leave such a condition to a reading, as it is written.
    refute_includes spec.cases(:call_back), " or :slow"
  end

  # A name with a line break stands on one line, the break as a space, in every answer that words it and in every error;
  # and in data: the loader reads the break as a space, as the drawings write it. So every answer is that of the same
  # spec with a space there.
  def test_a_name_with_a_line_break_stands_on_one_line
    text = <<~RUBY
      product :"shop~", "a shop"
      actor :"host~", "a host" do
        role :"lead~", "leads"
      end
      define :"order~", "what is bought" do
        states :open, :"paid~"
        flag :"late~", "it is late"
      end
      define :"till~", "a till", in: :"order~"
      setting :"credit~", "one may pay later", by: :"lead~", default: true
      action :"buy~", "to buy", changes: :"order~", from: :open, to: :"paid~", by: :"lead~", if: { "order~": :"late~" }
      action :"look~", "to look", reads: :"order~", by: :"host~", if: [:"paid~", :"credit~"]
      event :"closing~", "the shop closes", changes: :"order~", to: :"paid~"
      scenario :"open_shop~", :"host~", "to open" do
        step :"lead~", :"buy~", if: :"late~"
      end
      scenario :"shut~", :"host~", "to shut", status: :draft do
        step :"lead~", "locks the door"
      end
      journey :"day~", :"host~", "a day", through: :"open_shop~"
      question "why?", about: :"order~"
    RUBY
    load = ->(more, written = text) { alone(written.gsub("~", more)) }
    asked = lambda do |book|
      all = book.names(*Vademecum::NAMING)
      [book.summary, book.gaps_report, book.status, book.stats, book.cases, book.sketch, book.draw, book.data, book.covered(*book.names(:scenario).first(1)),
       *[*all, *book.locals.map(&:name)].map { book.about(it) }, *book.names(:action, :event).map { book.who(it) },
       *book.names(:actor, :role).map { book.may(it) }, *book.names(:scenario, :journey).map { book.scenario(it) },
       *book.names(:scenario, :journey, :action).map { book.cases(it) }]
    end
    broken = load.(' \n x')
    asked.(load.(" x")).zip(asked.(broken)).each { |spaced, got| assert_equal spaced, got }

    said = ->(error, &block) { assert_raises(error, &block).message.lines.first.chomp }
    assert_equal ":orde x is not a name in the spec. Did you mean :order x?", said.(Vademecum::Unknown) { broken.about(:"orde \r\n x") }
    assert_equal "main.rb:12: :ordr x is not a place, a thing or an actor. Did you mean :order x?",
                 said.(Vademecum::Error) { load.(' \n x', text.sub('reads: :"order~"', 'reads: :"ordr~"')) }
    assert_equal "main.rb:9: :order x was already introduced at main.rb:5",
                 said.(Vademecum::Error) { load.(' \n x', text.sub(':"till~", "a till", in: :"order~"', ':"order~", "a till"')) }
  end

  # A line break in a sentence, a carriage return among them, is one space in every answer, as in the drawings: each
  # answer is that of the same spec with a space there. At the start and at the end of a sentence it is nothing, with
  # the space around it: each answer is that of the spec without it. Only a quoted statement shows the break, as Ruby
  # writes it, and the data keeps it.
  def test_a_sentence_with_a_line_break_stands_on_one_line
    text = <<~RUBY
      product :shop, "a~shop", because: "so~it is"
      actor :clerk, "who~sells", because: "so~it is"
      external :bank, "a~bank"
      place :counter, "where~it is sold" do
        accessed_by :clerk
      end
      define :sale, "what~is sold" do
        states :open, paid: "money~came"
        flag :late, "it~is late"
      end
      setting :credit, "pay~later", by: :clerk, default: "a~b"
      action :sell, "to~sell", creates: :sale, because: "so~it is" do
        allow :clerk, if: "it~is open", unless: "it~is late", because: "so~it is"
        never if: "it~is night", because: "so~it is"
        effect "the bank~is told", via: :bank, if: "it~is open", because: "so~it is"
        effect "the sale~is paid", changes: :sale, to: :paid
      end
      event :closing, "the shop~closes", changes: :sale, to: :paid do
        effect "all~go home", because: "so~it is"
      end
      scenario :day, :clerk, "to~sell", because: "so~it is" do
        step :clerk, :sell, "at~noon", because: "so~it is"
        step :clerk, "goes~home", because: "so~it is"
      end
      scenario :night, :clerk, "to~rest", status: :draft do
        step :clerk, "goes~home"
      end
      journey :week, :clerk, "a~week", through: [:day, :night]
      rule :vat, "the~tax", source: ["the~act", "a~letter"], about: :sale, because: "so~it is" do
        formula ->(net:) {
          net * 2
        }
        example net: 1, gives: 2
      end
      limit :most, "how~many", 3, :requests, per: [1, :days], because: "so~it is"
      question "what~now?", about: :sell, recommended: "wait~a day", because: "so~it is"
      question "and~then?", about: :sale, assumed: "go~on", because: "so~it is"
      question "why~so?"
    RUBY
    asked = lambda do |book|
      all = [*book.names(*Vademecum::NAMING), *book.locals.map(&:name)]
      { summary: book.summary, gaps: book.gaps_report, status: book.status, stats: book.stats, cases: book.cases,
        sketch: book.sketch, draw: book.draw, data: book.data, **all.to_h { [[:about, it], book.about(it)] },
        **book.names(:action, :event).to_h { [[:who, it], book.who(it)] }, may: book.may(:clerk),
        **book.names(:scenario, :journey).to_h { [[:scenario, it], book.scenario(it)] },
        **book.names(:scenario, :journey, :action).to_h { [[:cases, it], book.cases(it)] } }
    end
    spaced = alone(text.gsub("~", " "), &asked)
    ['\n', '\r\n', '\r', ' \n  '].each do |more|
      broken = alone(text.gsub("~", more), &asked)
      assert_includes JSON.parse(broken.delete(:data))["actions"].map { it["text"] }, "to#{"\"#{more}\"".undump}sell"
      broken.each do |what, got|
        assert_equal spaced.fetch(what), got.gsub(/ *#{Regexp.escape(more.strip)} */, " "), "#{what} #{more}"
      end

      edged = alone(text.gsub("~", " ").gsub(/"([^"]*)"/) { "\"#{more}#{$1}#{more}\"" }, &asked)
      assert_includes JSON.parse(edged.delete(:data))["actions"].map { it["text"] }, "\"#{more}to sell#{more}\"".undump
      edged.each do |what, got|
        # A quoted condition is longer by its breaks, so the rows of what cases leaves to a reading may end elsewhere.
        whole, got = [spaced.fetch(what), got.gsub(/ *#{Regexp.escape(more.strip)} */, "")].map do |answer|
          answer.sub(/^Left to a reading.*/m) { it.split.join(" ") }
        end
        assert_equal whole, got, "#{what} #{more} at the edges"
      end
    end

    assert_includes spaced.fetch(%i[about vat]), "\n    formula ->(net:) {   (main.rb:"
    assert_equal ["formula ->(net:) {\n    net * 2\n  }"],
                 JSON.parse(spaced.fetch(:data))["rules"][0]["formulas"].map { it["text"] }
  end

  # The name of an area and the sentence of one in a file of its own: the overview of the product says both.
  def test_an_area_s_sentence_with_a_line_break_stands_on_one_line
    shop = book("", "", "sales.rb": "area :sales, \"what\\nis sold\"\nquestion \"why\\rso?\", about: :order\n")
    assert_includes shop.about(:shop), "\n    :sales — what is sold (sales.rb: actions 0"
    assert_includes shop.about(:sales), "\n  what is sold"
    assert_includes shop.status, "  why so?   about :order"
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

  # status: what waits. Every question once, in the order in which it holds work up, with the marked scenarios along
  # whose way it stands; the scenarios in progress and the drafts, each with the meaning of its mark.
  def test_status_says_what_waits_in_the_order_in_which_it_holds_work_up
    spec = marked
    here = ->(fragment) { "   (#{at fragment, MARKED})" }
    assert_equal ["Open questions: 7. Scenarios in progress: 1. Drafts: 1.", "",
                  "Questions (7):",
                  "  [in progress :get_it_wrapped; draft :hand_out_vouchers] May a clerk wrap an order or give a " \
                  "voucher to themselves?   about :wrap, :give_voucher#{here.("to themselves")}",
                  "  [in progress :get_it_wrapped] Is the paper recycled?   about :one_paper#{here.("recycled")}",
                  "  [in progress :get_it_wrapped] Which paper do we use?   about :wrap#{here.("Which paper")}",
                  "  [draft :hand_out_vouchers] How long is a voucher good for?   about :voucher#{here.("good for")}",
                  "  Who are our buyers?   without about:#{here.("Who are our buyers")}",
                  "  Do we deliver?   about :shop (the product)#{here.("Do we deliver")}",
                  "  Do buyers pay ahead?   about :pay#{here.("pay ahead")}", "",
                  "Scenarios in progress (1): #{IN_PROGRESS}",
                  "  :get_it_wrapped, as :buyer — to have an order wrapped; questions along the way (3)" \
                  "#{here.("scenario :get_it")}",
                  "Whether one of them is finished, the tool cannot tell: the tracker or the owner can. Once the " \
                  "system does it, take status: off at its line.", "",
                  "Drafts (1): #{DRAFT}",
                  "  :hand_out_vouchers, as :clerk — to thank buyers who come back; questions along the way (2)" \
                  "#{here.("scenario :hand_out")}",
                  "Once the owner has agreed to build it, write status: :in_progress at its line.", "",
                  "Gaps: #{spec.gaps.size}. Details: vademecum gaps DIR."].join("\n"), spec.status
    # The number of a scenario is the one its story gives, counted the same way.
    %i[get_it_wrapped hand_out_vouchers].each do |name|
      along = spec.scenario(name)[/^Questions along the way \((\d+)\):$/, 1]
      assert_includes spec.status, "  :#{name}, as :#{spec.intro(name).args[1]} — #{spec.intro(name).text}; " \
                                   "questions along the way (#{along})   "
    end
  end

  # A spec that marks no scenario, as one drawn from a system that exists: only its questions wait. One where nothing
  # waits says so in one line, and how many gaps there are.
  def test_status_without_marks_and_without_questions
    assert wrapped.status.start_with?("Open questions: 9. Scenarios in progress: 0. Drafts: 0.\n\nQuestions (9):\n" \
                                      "  Which paper do we use?   about :wrap   (#{at "Which paper"})\n")
    refute_match(/Scenarios in progress \(|Drafts \(|\[in progress|\[draft/, wrapped.status)
    calm = book("", %(scenario :pay_up, :buyer, "to pay" do\n  step :buyer, :pay\nend\n))
    assert_equal "Open questions: 0. Scenarios in progress: 0. Drafts: 0.\n" \
                 "Nothing waits: no question is open, and the system does every scenario.\n" \
                 "Gaps: #{calm.gaps.size}. Details: vademecum gaps DIR.", calm.status
  end

  # A number is printed as it is: a fraction that is a finite decimal as one, any other as the fraction, never rounded;
  # and in a list, a hash or a range as anywhere else.
  def test_an_exact_number_is_printed_exactly
    { "0.23r" => "0.23r", "2r" => "2r", "-1/2r" => "-0.5r", "1/8r" => "0.125r", "1/3r" => "1/3r", "-7/3r" => "-7/3r", "22/7r" => "22/7r",
      "0.0000001r" => "0.0000001r", "123456789012345678901234567890.5r" => "123456789012345678901234567890.5r", "0r" => "0r",
      "[1/3r, 0.5r]" => "[1/3r, 0.5r]", "{ net: 1/3r, 0.5r => [2r], \"a b\": 1, \"of\" => {}, :+ => 1 }" => "{net: 1/3r, 0.5r => [2r], \"a b\": 1, \"of\" => {}, \"+\": 1}",
      "1/2r..3/2r" => "0.5r..1.5r", "1/3r...1" => "1/3r...1", "(1/3r..)" => "1/3r..", "..0.5r" => "..0.5r", "[{ a: 1/2r..1 }]" => "[{a: 0.5r..1}]",
      "0.5" => "0.5", "3" => "3" }.each do |written, shown|
      spec = alone(%(product :p, "p"\nsetting :x, "x", default: #{written}\n))
      assert spec.about(:x).end_with?("default: #{shown}"), "#{written}: #{spec.about(:x)}"
      range = JSON.parse(spec.data)["settings"].first["default"]
      assert_equal({ "ruby" => shown }, range) if written.include?("..") && !written.start_with?("[")
      assert alone(%(product :p, "p"\nsetting :x, "x", default: #{shown}\n)), "what is printed can be written"
    end
    { "1/3r, :hours" => "1/3 hours", "0.5r, :hours, per: [1r, :days]" => "0.5 hours per 1 day", "2/3r, :days, per: [4/3r, :days]" => "2/3 days per 4/3 days" }.each do |written, shown|
      assert_includes alone(%(product :p, "p"\nlimit :x, "x", #{written}\n)).about(:x), "amount: #{shown}"
    end
    error = assert_raises(Vademecum::Error) do
      alone(%(product :p, "p"\nrule :x, "x" do\n  formula ->(a:) { a / 3 }\n  example a: 1r, gives: 0.3333333333333333r\nend\n))
    end
    assert_match(/:4: the formula of :x gives 1\/3r, but the example says 0\.3333333333333333r\z/, error.message)
  end

  # The same question said twice on one line: the first line counts what is said. The list has it once when it is along
  # the way of a marked scenario, and twice when it is along none.
  def test_status_counts_a_question_said_twice_on_one_line_twice
    { sale: ["Assumed without the owner (1): ", 1], poster: ["Assumed without the owner (2): ", 2] }.each do |about, (head, times)|
      book = twice_about(about)
      line = "Open questions: 2 (assumed without the owner 2). Scenarios in progress: 0. Drafts: 1."
      assert_equal line, book.status.lines(chomp: true).first
      assert_includes book.summary, line
      assert_includes book.status, "\n#{head}"
      assert_equal times, book.status.scan("Who counts?   about :#{about}").size
    end
  end

  # Marks without a single question: the scenarios wait, and there is no part for questions.
  def test_status_with_marks_and_without_questions
    pay_up = %(scenario :pay_up, :buyer, "to pay", status: :draft do\n  step :buyer, :pay\nend\n)
    spec = book("", pay_up)
    assert_equal ["Open questions: 0. Scenarios in progress: 0. Drafts: 1.", "", "Drafts (1): #{DRAFT}",
                  "  :pay_up, as :buyer — to pay; questions along the way (0)   (#{at "scenario :pay_up", pay_up})",
                  "Once the owner has agreed to build it, write status: :in_progress at its line.", "",
                  "Gaps: #{spec.gaps.size}. Details: vademecum gaps DIR."].join("\n"), spec.status
  end

  # A marked scenario says, under its sentence, what its mark means and the edit that moves it on, at its line; a
  # journey shows the mark next to each of its scenarios that carries one. A scenario that is done says nothing more.
  def test_a_marked_scenario_says_what_its_mark_means_and_how_it_moves_on
    spec = marked
    wrap, vouchers = at("scenario :get_it", MARKED), at("scenario :hand_out", MARKED)
    assert_includes spec.scenario(:get_it_wrapped), "  to have an order wrapped\n  #{IN_PROGRESS} Once the system " \
                                                    "does it, take status: off at #{wrap}.\n  areas: "
    assert_includes spec.about(:get_it_wrapped), "  to have an order wrapped\n  #{IN_PROGRESS} Once the system " \
                                                 "does it, take status: off at #{wrap}.\n  as :buyer\n"
    assert_includes spec.scenario(:hand_out_vouchers), "  to thank buyers who come back\n  #{DRAFT} Once the owner " \
                                                       "has agreed to build it, write status: :in_progress at " \
                                                       "#{vouchers}.\n  areas: "
    assert_includes spec.about(:hand_out_vouchers), "  to thank buyers who come back\n  #{DRAFT} Once the owner has " \
                                                    "agreed to build it, write status: :in_progress at " \
                                                    "#{vouchers}.\n  as :clerk\n"
    [spec.scenario(:buy), spec.about(:buy), spec.about(:visit), wrapped.scenario(:buy)].each do
      refute_includes it, "status:"
    end
    trip = spec.scenario(:visit)
    assert_includes trip, "\n1. :buy: to get what they chose (#{at "scenario :buy,", MARKED})\n"
    assert_includes trip, "\n2. :hand_out_vouchers (status: :draft): to thank buyers who come back (#{vouchers})\n"
  end

  # check and the product's overview give the numbers; the overview only when a scenario carries a mark.
  def test_check_and_the_product_count_what_waits
    assert marked.summary.end_with?("\nOpen questions: 7. Scenarios in progress: 1. Drafts: 1. " \
                                    "What waits: vademecum status DIR."), marked.summary
    assert_includes marked.about(:shop), "In numbers: actions 3, scenarios 3 (in progress 1, drafts 1), rules 1, "
    assert_includes wrapped.about(:shop), "In numbers: actions 3, scenarios 4, rules 3, "
  end

  # status with answers: the questions assumed without the owner first, apart, each with its answer and why; then the
  # others in the order in which they hold work up, a recommended one with its answer and why. The first line counts
  # both kinds, and check says the same. A because: on a question with neither stays out of status.
  def test_status_puts_what_was_assumed_first_and_the_recommendations_under_their_questions
    spec = asked
    here = ->(fragment) { "   (#{at fragment, ASKED})" }
    first = "Open questions: 8 (assumed without the owner 2, with a recommendation 3). Scenarios in progress: 1. " \
            "Drafts: 1."
    assert_equal [first, "",
                  "Assumed without the owner (2): something is built on each. Confirm it, or say what holds instead.",
                  "  [in progress :get_it_wrapped] Is the paper recycled?   about :one_paper#{here.("recycled")}",
                  "      assumed: yes", "      because: the shop buys no other",
                  "  Do buyers pay ahead?   about :pay#{here.("pay ahead")}",
                  "      assumed: no: they pay when they collect", "",
                  "Questions (6):",
                  "  [in progress :get_it_wrapped; draft :hand_out_vouchers] May a clerk wrap an order or give a " \
                  "voucher to themselves?   about :wrap, :give_voucher#{here.("to themselves")}",
                  "  [in progress :get_it_wrapped] Which paper do we use?   about :wrap#{here.("Which paper")}",
                  "      recommended: #{PAPER}", "      because: the clerks wrap in it now",
                  "  [in progress :get_it_wrapped] When is an order a gift?   about :gift#{here.("a gift?")}",
                  "      recommended: when the buyer says so", "      because: only the buyer knows",
                  "  [draft :hand_out_vouchers] How long is a voucher good for?   about :voucher#{here.("good for")}",
                  "      recommended: a year",
                  "  Who are our buyers?   without about:#{here.("Who are our buyers")}",
                  "  Do we deliver?   about :shop (the product)#{here.("Do we deliver")}", "",
                  "Scenarios in progress (1): #{IN_PROGRESS}",
                  "  :get_it_wrapped, as :buyer — to have an order wrapped; questions along the way (4)" \
                  "#{here.("scenario :get_it")}",
                  "Whether one of them is finished, the tool cannot tell: the tracker or the owner can. Once the " \
                  "system does it, take status: off at its line.", "",
                  "Drafts (1): #{DRAFT}",
                  "  :hand_out_vouchers, as :clerk — to thank buyers who come back; questions along the way (2)" \
                  "#{here.("scenario :hand_out")}",
                  "Once the owner has agreed to build it, write status: :in_progress at its line.", "",
                  "Gaps: #{spec.gaps.size}. Details: vademecum gaps DIR."].join("\n"), spec.status
    assert spec.summary.end_with?("\n#{first} What waits: vademecum status DIR."), spec.summary
    only = ->(kind) { book("", MARKED.sub('ahead?", about: :pay', "ahead?\", about: :pay, #{kind}: \"no\"")) }
    assert only.(:assumed).status.start_with?("Open questions: 7 (assumed without the owner 1). Scenarios")
    assert only.(:recommended).status.start_with?("Open questions: 7 (with a recommendation 1). Scenarios")
  end

  # Wherever a question is printed with its text, its answer and why stand under it: along the way of a story, next to
  # a gap, under the cases of an action (wrapped as the rest of cases). about quotes the whole statement, as it does
  # every statement, and is the only answer that shows the because: of a question with neither.
  def test_the_answer_of_a_question_stands_wherever_the_question_is_printed
    spec = asked
    assert_includes spec.scenario(:get_it_wrapped), "Questions along the way (4):\n" \
                                                    "    May a clerk wrap an order or give a voucher to " \
                                                    "themselves?   (#{at "to themselves", ASKED})\n" \
                                                    "    Is the paper recycled?   (#{at "recycled", ASKED})\n" \
                                                    "      assumed: yes\n      because: the shop buys no other\n" \
                                                    "    Which paper do we use?   (#{at "Which paper", ASKED})\n" \
                                                    "      recommended: #{PAPER}\n" \
                                                    "      because: the clerks wrap in it now\n"
    assert_includes spec.gaps_report, "      question about this name: When is an order a gift?   " \
                                      "(#{at "a gift?", ASKED})\n        recommended: when the buyer says so\n" \
                                      "        because: only the buyer knows\n"
    assert_includes spec.cases(:wrap), "    question about this name: Which paper do we use?   " \
                                       "(#{at "Which paper", ASKED})\n" \
                                       "      recommended: the brown paper from the roll behind the counter for " \
                                       "every order, and the festive\n" \
                                       "        paper only when the buyer asks for it\n" \
                                       "      because: the clerks wrap in it now\n"
    # An assumed answer is no answer: the question still holds the cases of its action, and stands next to its gap.
    assert_includes spec.cases(:pay), "A question under an action holds all its cases until the owner answers."
    assert_includes spec.cases(:pay), "      assumed: no: they pay when they collect\n"
    gift = book("", ASKED.sub("gift?\", about: :gift, recommended:", "gift?\", about: :gift, assumed:")).gaps_report
    assert_includes gift, "Gaps: 10; a question about the same name stands next to 2 of them."
    assert_includes gift, "(a state of :order)   (#{at "states :open", ASKED})\n" \
                          "      question about this name: When is an order a gift?   (#{at "a gift?", ASKED})\n" \
                          "        assumed: when the buyer says so\n"
    assert_includes spec.about(:pay), %(    question "Do buyers pay ahead?", about: :pay, ) +
                                      %(assumed: "no: they pay when they collect"   (#{at "pay ahead", ASKED}))
    assert_includes spec.about(:shop), %(    question "Who are our buyers?", because: "nobody has looked"   )
    [spec.status, spec.scenario(:get_it_wrapped), spec.gaps_report, spec.cases].each do
      refute_includes it, "nobody has looked"
    end
    # A question with neither prints as before, next to one with an answer.
    assert_includes spec.scenario(:hand_out_vouchers), "Questions along the way (2):\n" \
                                                       "    How long is a voucher good for?   " \
                                                       "(#{at "good for", ASKED})\n      recommended: a year\n" \
                                                       "    May a clerk wrap an order or give a voucher to " \
                                                       "themselves?   (#{at "to themselves", ASKED})"
  end

  # A mark is no name of the spec: :draft, a state of a voucher, is not mentioned by the draft. A setting whose default
  # is that state does mention it: a default is a value of the spec.
  def test_a_mark_mentions_no_name_and_a_default_does
    about = marked.about(:draft)
    assert_includes about, ":draft — state in :voucher"
    assert_includes about, "These mention :draft:\n" +
                           %(    setting :new_vouchers, "what a new voucher is", by: :clerk, default: :draft   ) +
                           "(#{at "setting :new_vouchers", MARKED})"
    refute_includes about, "hand_out_vouchers"
  end

  # because: and about: on a line of kinds or states are of the line, as on every other word: no value has their name,
  # and the line is quoted with them where the thing and where one of its values is asked about.
  def test_a_line_of_kinds_or_states_says_why_and_what_about
    said = ', because: "the post asks", about: :buyer'
    [["kinds :small, :big", %i[small big]], ['kinds small: "in a bag", big: "in a box"', %i[small big]],
     ["states :packed, :sent", %i[packed sent]], ['states :packed, sent: "on its way"', %i[packed sent]],
     ['states :label, "what is on it", :white, :red', %i[label white red]],
     ['states :label, "what is on it", white: "plain", red: "urgent"', %i[label white red]]]
      .each do |written, names|
        parcel = book("", "define :parcel, \"what is sent\" do\n  #{written}#{said}\nend\n")
        quoted = "    #{written}#{said}   (main.rb:10)"
        assert_equal names, parcel.locals.select { it.owner == :parcel }.map(&:name), written
        assert_includes parcel.about(:parcel).lines(chomp: true), quoted
        names.each { assert_includes parcel.about(it).lines(chomp: true), quoted }
        %i[because about].each { |word| assert_raises(Vademecum::Unknown, written) { parcel.about(word) } }
      end
  end

  # Written first they are the line's all the same: what the thing starts as is the first value.
  def test_a_reason_written_first_is_no_initial_state
    parcel = book("", "define :parcel, \"a parcel\" do\n" \
                      "  states because: \"the post asks\", packed: \"shut\", sent: \"away\"\nend\n")
    assert_includes parcel.about(:parcel), "Starts as: :packed\n"
    error = assert_raises(Vademecum::Error) do
      book("", "define :parcel, \"a parcel\" do\n  kinds :small, :big, because: \"so\"\nend\n" \
               "action :weigh, \"to weigh\", reads: :parcel, by: :clerk, if: :because\n")
    end
    assert_includes error.message, "main.rb:12: :because is not a state, a kind, a value of a feature, a flag or a role in :parcel"
  end

  # A name is a name: a state called :because is one, and the reason of its line is not its sentence.
  def test_a_state_may_be_called_because
    parcel = book("", "define :parcel, \"a parcel\" do\n  states :because, :sent, because: \"the post asks\"\nend\n")
    assert_equal %i[because sent], parcel.values(:parcel, %i[state])
    assert_equal [":because — state in :parcel (main.rb:10)", "  not stated what it means: it has no sentence",
                  '    states :because, :sent, because: "the post asks"   (main.rb:10)'],
                 parcel.about(:because).lines(chomp: true).first(3)
    assert_includes parcel.gaps_report, "  :because — states in :parcel: :because has no sentence   (main.rb:10)"
  end

  # Ruby with its warnings on finds nothing to say about the tool: not when it loads, and not in any answer about any
  # name of the examples, nor in covered when a walk passed over something of every sort.
  def test_no_answer_makes_ruby_warn
    script = <<~'RUBY'
      root = ARGV.first
      %w[campfire accounting].each do |example|
        book = Vademecum.load(File.join(root, "examples", example))
        [book.summary, book.status, book.gaps_report, book.stats, book.data, book.draw, book.sketch, book.cases,
         book.page(written: "x")]
        passed = [:document, *Vademecum::Book::UNREAD.keys].to_h { [it, ["test/x"]] }
        book.covered_by(Vademecum::Tests.none.with(looked: 9, read: 1, passed:))
        book.covered_by(Vademecum::Tests.none)
        book.covered(*book.names(:scenario).first(2))
        [*book.names(*Vademecum::NAMING), *book.locals.map(&:name).uniq].each { book.about(it) }
        book.names(:action, :event).each { book.who(it) }
        book.names(:actor, :role).each { book.may(it) }
        book.names(:scenario, :journey).each { book.scenario(it) }
        book.names(:scenario, :journey, :action).each { book.cases(it) }
      end
      puts "done"
    RUBY
    root = File.expand_path("..", __dir__)
    out, err, = Open3.capture3(RbConfig.ruby, "-W", "-r", File.join(root, "lib", "vademecum", "command_line.rb"),
                               "-e", script, root)
    assert_equal ["done\n", ""], [out, err]
  end

  # Whoever acts is the creator when they performed the action that creates the thing, directly or by an effect, also
  # one said in another area. What happens by itself is performed by nobody.
  def test_the_creator_is_whoever_performed_the_action_that_creates_it_also_by_an_effect
    label = %(define :label, "a label on an order"\naction :peel, "to peel it off", deletes: :label, by: :clerk, if: :creator\n)
    pack  = ->(more) { %(action :pack, "to pack", on: :order, by: :clerk do\n  effect "a label", #{more}\nend\n) }
    said  = ->(book) { book.who(:peel)[/if they created it themselves \(.*?\)/] }
    assert_equal "if they created it themselves (:pack)", said.(book("", label + pack.("creates: :label")))
    both = %(action :print, "to print it", creates: :label, by: :clerk\n)
    assert_equal "if they created it themselves (:pack, :print)", said.(book("", label + pack.("creates: :label") + both))
    twice = pack.("creates: :label").sub("end\n", "  effect \"a second one\", creates: :label, if: :gift\nend\n")
    assert_equal "if they created it themselves (:pack)", said.(book("", label + twice)), "an action is named once"
    other = book("", label + pack.("because: \"it is so\""), "b.rb": %(area :b, "b"\neffect :pack, "a label", creates: :label\n))
    assert_equal "if they created it themselves (:pack)", said.(other)
    assert_includes other.cases(:peel), "peel.clerk.not_creator.refused"

    refused = "main.rb:10: :creator means nothing for :label: no action creates it, directly or by an effect (creates:)"
    drop = %(event :night, "the night comes", on: :order do\n  effect "a label", creates: :label\nend\n)
    [pack.("changes: :label"), drop].each do |more|
      assert_equal refused, assert_raises(Vademecum::Error) { book("", label + more) }.message
    end
    typo = assert_raises(Vademecum::Error) { book("", label + pack.("creates: :labl")) }.message
    assert_equal "main.rb:12: :labl is not a place, a thing or an actor. Did you mean :label?", typo
  end

  # A condition of starts_as reads as the same condition does on an action, also where it is no value of the entity: a
  # setting is on, whoever acts created it or owns it. data says the same of each name.
  def test_a_condition_of_starts_as_reads_as_on_an_action
    after = %(setting :credit, "pay later", default: true\n)
    assert_equal "#{FIRST}; :paid (if the setting :credit is on)", starts("  starts_as :paid, if: :credit\n", after)
    assert_equal "#{FIRST}; :paid (if :box is :big, unless the setting :credit is on and it rains)",
                 starts("  starts_as :paid, if: { box: :big }, unless: [:credit, \"it rains\"]\n",
                        %(#{after}define :box, "a box" do\n  kinds :big, :small\nend\n))
    made = %(action :make, "to make", creates: :order, by: :buyer\n)
    assert_equal "#{FIRST}; :paid (if they created it themselves (:make))", starts("  starts_as :paid, if: :creator\n", made)
    term = JSON.parse(book("  starts_as :paid, if: :credit\n", after).data)["entities"][0]["starts_as"][0]["if"]
    assert_equal [{ "name" => "credit", "sort" => "setting", "entity" => nil }], term
  end

  # if: { thing: [:a, :b] }: another thing is one of these. The loader checks each name, who says the choice, data has
  # them as the values of one term, and the vocabulary names the form.
  def test_a_condition_on_another_thing_may_name_several_of_its_values
    spec = lambda do |names|
      book("", <<~RUBY)
        define :customer, "who buys often" do
          states :new, :active, :gone
          kinds :private, :company
          flag :late, "pays late"
        end
        action :greet, "to greet", on: :order, by: :clerk, if: { customer: #{names} }
      RUBY
    end
    assert_includes spec.("[:new, :active]").who(:greet), "  :clerk  if :customer is :new or :active   (main.rb:14)"
    assert_includes spec.("[:new, :company, :late]").who(:greet), "if :customer is :new, :company or :late   "
    term = JSON.parse(spec.("[:new, :late]").data)["actions"].last["if"]
    assert_equal [{ "entity" => "customer", "values" => [{ "name" => "new", "sort" => "state" },
                                                         { "name" => "late", "sort" => "flag" }] }], term
    error = assert_raises(Vademecum::Error) { spec.("[:new, :activ]") }
    assert_equal "main.rb:14: :activ is not a kind, a state, a value of a feature, a flag or a role in :customer. " \
                 "Did you mean :active?", error.message
    words = File.read(File.join(__dir__, "..", "docs", "words.md"), encoding: Encoding::UTF_8)
    assert_match(/^\| `if: \{ user: :active \}` .*\n\| `if: \{ customer: \[:new, :active\] \}` /, words)
  end

  # What a step may be taken for: every sort of name the thing of its action has, as the vocabulary says.
  def test_a_step_is_taken_for_any_value_of_the_thing_of_its_action
    walk = ->(name) { %(action :greet, "to greet", on: :order, by: :clerk\nscenario :x, :clerk, "x" do\n  step :clerk, :greet, if: :#{name}\nend\n) }
    %w[paid festive big].each { assert_includes book("  flag :big, \"it is big\"\n", walk.(it)).scenario(:x), "(:#{it})" }
    kinds = "define :box, \"a box\" do\n  kinds :small, :large\nend\n#{walk.("small").sub("on: :order", "on: :box")}"
    assert_includes book("", kinds).scenario(:x), "(:small)"
    role = "actor :host, \"a host\" do\n  role :lead, \"leads\"\nend\n#{walk.("lead").sub("on: :order", "on: :host")}"
    assert_includes book("", role).scenario(:x), "(:lead)"
    row = File.read(File.join(__dir__, "..", "docs", "words.md"), encoding: Encoding::UTF_8)[/^\| `step :who, :action, .*$/]
    assert_includes row, "`if:` → a kind, a state, a value of a feature, a flag or a role of the thing of that action."
  end

  # A list in to: of an effect: the thing ends in one of them. The loader checks each name, the story and the drawings
  # say the choice, the life has an arrow to each state, data has the names, and the vocabulary names the forms.
  def test_an_effect_may_name_several_states_and_flags
    spec = lambda do |more, ifs = ""|
      book("", <<~RUBY)
        define :claim, "what somebody asks to have back" do
          states :sent, :paid, :void
          flag :late, "it came late"
          flag :read, "somebody read it"
        end
        action :judge, "to judge a claim", on: :claim, by: :clerk do
          effect "the claim is closed", changes: :claim, #{more}#{ifs}
        end
        scenario :judging, :clerk, "to close claims" do
          step :clerk, :judge
        end
      RUBY
    end
    chosen = spec.("to: [:paid, :void]", ", if: :late, because: \"it is so\"")
    said = "the claim is closed; :claim is then :paid or :void (if :claim is :late); because it is so"
    assert_includes chosen.scenario(:judging), "     then: #{said}\n"
    assert_includes chosen.draw(:scenario, :judging).gsub(/<br\/?>/, " ").gsub("#59;", ";"), ":claim is then :paid"
    assert_includes chosen.sketch(:scenario, :judging).split.join(" "), "; :claim is then :paid or :void"
    life = chosen.draw(:states, :claim)
    %w[paid void].each { assert_match(/--> s_#{it}\b/, life) }
    effect = JSON.parse(chosen.data)["actions"].last["effects"].first
    assert_equal [%w[paid void], [], []], effect.values_at("to", "sets", "clears")
    assert_equal %w[paid void], JSON.parse(chosen.data)["entities"].last["moves"].first["to"]

    flags = spec.("to: :paid, sets: [:late, :read]")
    assert_includes flags.scenario(:judging), "     then: the claim is closed\n"
    assert_equal [%w[paid], %w[late read], []],
                 JSON.parse(flags.data)["actions"].last["effects"].first.values_at("to", "sets", "clears")
    assert_equal %w[late read], JSON.parse(spec.("clears: [:late, :read]").data)["actions"].last["effects"].first["clears"]

    words = File.read(File.join(__dir__, "..", "docs", "words.md"), encoding: Encoding::UTF_8)
    assert_includes words, "`to:` → a state or a value of a feature (with a list, the thing ends in one of them), `sets:` and `clears:` → a flag or a list of flags."
  end

  private
    # A spec that asks one question twice on one line; only :sale is along the way of its draft.
    def twice_about(name)
      Dir.mktmpdir("vademecum-twice") do |dir|
        question = "question \"Who counts?\", about: :#{name}, assumed: \"me\""
        File.write(File.join(dir, "main.rb"), <<~RUBY)
          product :shop, "a shop"
          actor :clerk, "somebody who sells"
          define :sale, "a sale"
          define :poster, "a poster"
          action :sell, "to sell", creates: :sale, by: :clerk
          scenario :serve, :clerk, "to serve somebody", status: :draft do
            step :clerk, :sell
          end
          #{question}; #{question}
        RUBY
        Vademecum.load(dir)
      end
    end

    def starts(order = "", after = "") = book(order, after).about(:order).lines(chomp: true).grep(/\AStarts as/).first

    def wrapped = @wrapped ||= book("", WRAP, "packing.rb": PACKING)
    def marked  = @marked ||= book("", MARKED)
    def asked   = @asked ||= book("", ASKED)

    # Where a line of SHOP and what follows it (WRAP unless said) stands in main.rb.
    def at(fragment, after = WRAP)
      "main.rb:#{(SHOP.sub("  # order\n", "") + after).lines.index { it.include?(fragment) } + 1}"
    end

    # A spec of one file, with nothing of the shop in it.
    def alone(text)
      Dir.mktmpdir("vademecum-answers") do |dir|
        File.write(File.join(dir, "main.rb"), text)
        Vademecum.load(dir).then { block_given? ? yield(it) : it }   # a formula is quoted from the file
      end
    end

    def book(order, after, **more)
      Dir.mktmpdir("vademecum-answers") do |dir|
        File.write(File.join(dir, "main.rb"), SHOP.sub("  # order\n", order) + after)
        more.each { |name, text| File.write(File.join(dir, name.to_s), text) }
        Vademecum.load(dir)
      end
    end
end
