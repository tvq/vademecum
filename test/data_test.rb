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

  # A spec that says every word of the vocabulary.
  EVERY = <<~'SPEC'
    product :fair, "a village fair"
    external :band, "somebody who plays"
    actor :host, "somebody who runs the fair" do
      one    :badge, "a badge"
      many   :tent
      states :fresh, :tired
      states :hat, "what they wear", :red, :blue
      starts_as :blue
      flag   :late, "came late"
      role   :chief, "the first of the hosts"
    end
    place :field, "where the fair is" do
      accessed_by :host
      kinds :dry, :wet
      flag  :full, "nobody else fits"
    end
    define :tent, "a tent", in: :field
    action :pitch, "to pitch a tent", creates: :tent do
      allow :chief
      never if: "it storms"
      effect "it stands"
    end
    event :storm, "a storm comes", changes: :host, to: :tired
    scenario :open, :host, "to open the fair" do
      step :chief, :pitch
    end
    journey :summer, :host, "to get through a summer", through: [:open]
    rule :price, "what a tent costs" do
      formula ->(days:) { days * 2 }
      example days: 1, gives: 2
    end
    limit :tents, "tents on the field", 9, :requests
    setting :music, "there is music"
    question "Who pays the band?"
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
    clerk = shop("")["actors"].first
    assert_equal({ "name" => "junior", "text" => "a clerk who learns", "is" => nil,
                   "because" => "everybody starts so", "about" => ["till"], "area" => nil,
                   "at" => { "file" => "main.rb", "line" => 3, "last_line" => 3 } }, clerk["roles"].first)
    assert_equal({ "file" => "main.rb", "line" => 2, "last_line" => 5 }, clerk["at"])
  end

  # Every fact of a scenario against the prose of `scenario NAME` and the spec's own lines.
  def test_every_scenario_is_there_with_its_hero_status_areas_and_steps
    BOOKS.each_value do |book|
      data = read(book)["scenarios"]
      assert_equal book.names(:scenario).map(&:to_s), data.map { it["name"] }
      data.each do |scenario|
        line, prose = book.intro(scenario["name"].to_sym), book.scenario(scenario["name"].to_sym)
        steps = book.inner(line, :step)
        assert_equal [line.args[1].to_s, line.text, "done"], scenario.values_at("hero", "text", "status")
        assert_includes prose, "\n  areas: #{scenario["areas"].empty? ? "the whole product" : syms(scenario["areas"])}\n"
        assert_equal (1..steps.size).to_a, scenario["steps"].map { it["number"] }
        assert_equal steps.map { [it.args[0].to_s, it.text, it.line] },
                     scenario["steps"].map { [it["who"], it["text"], it["at"]["line"]] }
        story = prose[/^Steps:\n.*?(?=^Events along the way)/m]
        assert_equal story.scan(/^     then: /).size, scenario["steps"].sum { it["effects"].size }, scenario["name"]
      end
    end
  end

  def test_what_stands_along_a_scenario_is_what_its_prose_says
    BOOKS.each_value do |book|
      read(book)["scenarios"].each do |scenario|
        prose, along = book.scenario(scenario["name"].to_sym), scenario["along"]
        counts = prose.scan(/^(?:Events|Rules and limits|Questions) along the way \((\d+)\)/).flatten.map(&:to_i)
        assert_equal counts, along.values_at("events", "rules", "questions").map(&:size), scenario["name"]
        along["events"].each { assert_includes prose, "\n   :#{it}: " }
        along["questions"].each { assert_includes prose, "\n    #{it["text"]}   (" }
      end
    end
  end

  def test_a_journey_says_the_areas_and_what_stands_along_the_way_like_a_scenario
    BOOKS.each_value do |book|
      read(book)["journeys"].each do |journey|
        prose  = book.scenario(journey["name"].to_sym)
        counts = prose.scan(/^(?:Events|Rules and limits|Questions) along the way \((\d+)\)/).flatten.map(&:to_i)
        assert_includes prose, "\n  areas: #{journey["areas"].empty? ? "the whole product" : syms(journey["areas"])}\n"
        assert_equal counts, journey["along"].values_at("events", "rules", "questions").map(&:size), journey["name"]
      end
    end
  end

  # The drawing shows five of what follows a message and says how many more; the document leaves none out.
  def test_a_step_carries_every_effect_the_drawing_chooses_for_it
    post = named(read(BOOKS[:campfire])["scenarios"], "post_message")["steps"].first
    assert_equal ["post", "member", 1], post.values_at("action", "who", "number")
    effects = BOOKS[:campfire].effects(BOOKS[:campfire].intro(:post))
    assert_operator effects.size, :>, Vademecum::Book::SHOWN + 1
    assert_equal effects.map(&:text), post["effects"].map { it["text"] }
    preview = post["effects"].find { it["via"] }
    assert_equal ["web_page", nil, nil, "conversation"], preview.values_at("via", "touches", "entity", "area")
    assert_includes post["effects"].map { it["at"]["file"] }, "bots.rb", "an effect said in another area"
  end

  def test_a_step_for_one_kind_leaves_out_what_follows_for_another
    scenarios = read(BOOKS[:campfire])["scenarios"]
    open, direct = %w[create_open_room start_direct_conversation].map { named(scenarios, it)["steps"].first }
    assert_equal %w[open direct].map { [term(it, "kind", "room")] }, [open["if"], direct["if"]]
    said = "instead of a second room for the same set of people, the existing one opens"
    assert_equal [false, true], [open, direct].map { |step| step["effects"].any? { it["text"] == said } }
  end

  def test_a_scenario_in_progress_a_step_outside_the_system_and_a_journey
    data = shop(<<~'SPEC')
      define :sale, "what somebody bought", in: :till do
        states :open, :closed
        flag :late, "it was made after hours"
      end
      action :sell, "to sell", creates: :sale, by: :clerk
      action :close, "to close the till", changes: :sale, to: :closed, by: :clerk do
        effect "the sale is marked", changes: :sale, sets: :late, if: { sale: [:open, :closed] }, unless: "it is noon",
                                     because: "the owner asks", about: :till
        effect "a sale is thrown away", deletes: :sale, only: :open
      end
      scenario :serve, :clerk, "to serve somebody", status: :in_progress, because: "that is the job" do
        step :clerk, "says hello", because: "it is polite"
        step :clerk, :close, "locks the drawer"
      end
      scenario :idle, :clerk, "to wait", status: :draft do
        step :clerk, "waits"
      end
      journey :day, :junior, "to get through a day", through: [:idle, :serve]
      question "Who counts the money?", about: :sale, assumed: "the clerk", because: "nobody said"
    SPEC
    serve, idle = data["scenarios"]
    assert_equal ["in_progress", "that is the job", "draft"], [*serve.values_at("status", "because"), idle["status"]]
    hello, close = serve["steps"]
    assert_equal({ "number" => 1, "who" => "clerk", "action" => nil, "text" => "says hello", "if" => [], "allow" => [],
                   "never" => [], "effects" => [],
                   "because" => "it is polite", "about" => [], "area" => nil,
                   "at" => { "file" => "main.rb", "line" => 20, "last_line" => 20 } }, hello)
    marked, thrown = close["effects"]
    assert_equal({ "text" => "the sale is marked", "touches" => "changes", "entity" => "sale", "to" => [],
                   "sets" => ["late"], "clears" => [], "via" => nil,
                   "if" => [{ "entity" => "sale", "values" => %w[open closed].map { { "name" => it, "sort" => "state" } } }],
                   "unless" => [{ "text" => "it is noon" }],
                   "only" => [], "because" => "the owner asks", "about" => ["till"], "area" => nil,
                   "at" => { "file" => "main.rb", "line" => 15, "last_line" => 16 } }, marked)
    assert_equal ["deletes", "sale", ["open"]], thrown.values_at("touches", "entity", "only")
    question = serve["along"]["questions"].first
    assert_equal({ "text" => "Who counts the money?", "recommended" => nil, "assumed" => "the clerk",
                   "because" => "nobody said", "about" => ["sale"], "area" => nil,
                   "at" => { "file" => "main.rb", "line" => 27, "last_line" => 27 } }, question)
    assert_equal [question], data["questions"]
    assert_equal ["day", "junior", "to get through a day", %w[idle serve]],
                 data["journeys"].first.values_at("name", "hero", "text", "through")
  end

  # Who may take a step, and when never: the lines of its action, without those for others than who takes the step and
  # those for another kind or state than it is taken for. Against the prose of `scenario`, and one step by hand.
  def test_a_step_says_who_may_take_it_as_the_story_does
    BOOKS.each_value do |book|
      actions = read(book)["actions"].to_h { [it["name"], it] }
      read(book)["scenarios"].each do |scenario|
        prose = book.scenario(scenario["name"].to_sym)[/^Steps:\n(.*?)^Events along/m, 1].split(/^\d+\. /).drop(1)
        assert_equal prose.map { |step| %w[when never].map { step.scan(/^     #{it}: /).size } },
                     scenario["steps"].map { |step| step.values_at("allow", "never").map(&:size) }, scenario["name"]
        scenario["steps"].select { it["action"] }.each do |step|
          %w[allow never].each { assert_empty step[it] - actions[step["action"]][it], "the records of the action" }
        end
      end
    end
    ask = named(read(BOOKS[:campfire])["scenarios"], "ask_bot")["steps"].first
    assert_equal [1, 2], ask.values_at("allow", "never").map(&:size)
  end

  def test_a_step_leaves_out_what_is_said_for_others_and_for_another_state
    steps = shop(<<~'SPEC')["scenarios"].first["steps"]
      define :sale, "what somebody bought" do
        states :open, :closed
      end
      action :look, "to look at a sale", reads: :sale do
        allow :junior, if: :open
        allow :senior, if: :open, because: "somebody must"
        allow :senior, if: :closed
        allow :senior, unless: :open
        never if: :closed
        never if: "the shop burns"
        never unless: :open
      end
      scenario :check, :clerk, "to check the sales" do
        step :senior, "comes in"
        step :senior, :look, if: :open
      end
    SPEC
    assert_equal [[], []], steps.first.values_at("allow", "never")
    assert_equal [[["junior"], [term("open", "state", "sale")], nil],
                  [["senior"], [term("open", "state", "sale")], "somebody must"]],
                 steps.last["allow"].map { it.values_at("who", "if", "because") }
    assert_equal [[{ "text" => "the shop burns" }]], steps.last["never"].map { it["if"] }
  end

  def test_every_journey_is_there_with_its_scenarios_in_order
    BOOKS.each_value do |book|
      assert_equal book.lines(:journey).map { [it.name.to_s, it.args[1].to_s, it.opts[:through].map(&:to_s)] },
                   read(book)["journeys"].map { it.values_at("name", "hero", "through") }
    end
  end

  def test_every_action_and_event_is_there_with_what_it_does_and_all_that_follows
    BOOKS.each_value do |book|
      data = read(book)
      { "actions" => :action, "events" => :event }.each do |key, word|
        assert_equal book.lines(word).map { |line|
          verb, entity = line.opts.slice(*Vademecum::CRUD).first.map(&:to_s)
          [line.name.to_s, word.to_s, verb, entity, line.opts[:via]&.to_s, book.effects(line).map(&:text)]
        }, data[key].map { [*it.values_at("name", "word", "touches", "entity", "via"), it["effects"].map { |e| e["text"] }] }
      end
      assert_equal book.said.count { it.word == :effect },
                   data.values_at("actions", "events").flatten.sum { it["effects"].size }
    end
  end

  # Against the prose of `who`: a row for each name of each possibility, the gate, and a row for each never.
  def test_who_may_is_what_the_prose_of_who_says
    BOOKS.each_value do |book|
      read(book)["actions"].each do |action|
        prose = book.who(action["name"].to_sym)
        may   = prose[/^Who may:\n(.*?)^(?:Never|Nobody else)/m, 1].lines
        never = prose[/^Never \(wins.*?\n(.*?)^Nobody else/m, 1].to_s.lines
        assert_equal may.size, action["allow"].sum { it["who"].size }, action["name"]
        assert_equal never.size, action["never"].size, action["name"]
        assert_equal !action["gate"].nil?, may.any? { it.include?("belong to :#{action["gate"]}") }, action["name"]
        assert_equal may.count { it.include?("  no conditions") },
                     action["allow"].select { it["always"] }.sum { it["who"].size }, action["name"]
      end
    end
  end

  # Against the table of who may do what in `draw`: "yes" where a row that names them, or that they are heirs of, is
  # bare; "if" where only other rows do. The gate does not count in either.
  def test_a_row_without_a_condition_of_its_own_is_a_yes_of_the_table
    BOOKS.each_value do |book|
      head, _, *rows = book.draw.lines(chomp: true).drop_while { !it.start_with?("| area | action |") }
                           .take_while { it.start_with?("|") }.map { it.split("|", -1)[1...-1].map(&:strip) }
      table = rows.to_h { [it[1].delete("`"), head.drop(3).zip(it.drop(3)).to_h] }
      said  = read(book)["actions"].to_h do |action|
        [action["name"], head.drop(3).to_h do |who|
          mine = action["allow"].select { (it["who"] + it["heirs"]).include?(who) }
          [who, mine.empty? ? "" : (mine.any? { it["bare"] } ? "yes" : "if")]
        end]
      end
      assert_equal table, said
    end
    book = named(read(BOOKS[:accounting])["actions"], "issue")["allow"].first
    assert_equal [true, false], book.values_at("bare", "always"), "a gate, and no condition of its own"
  end

  def test_the_moves_the_conditions_and_the_reasons_of_an_action
    issue = named(read(BOOKS[:accounting])["actions"], "issue")
    assert_equal ["changes", "invoice", ["draft"], ["issued"], ["owner"], [], [], false, "company"],
                 issue.values_at("touches", "entity", "from", "to", "by", "if", "unless", "also_outside", "gate")
    edit = named(read(BOOKS[:campfire])["actions"], "edit_room")
    assert_equal [[], "room"], edit.values_at("by", "gate")
    assert_equal [[["member"], ["administrator"], [term("creator", "fixed")], false], [["administrator"], [], [], false]],
                 edit["allow"].map { it.values_at("who", "heirs", "if", "always") }
    assert_equal [[[term("direct", "kind", "room")], [], "the participants agreed to a private conversation, not to one whose " \
                                                 "circle someone will later widen", 40]],
                 edit["never"].map { [*it.values_at("if", "unless", "because"), it["at"]["line"]] }
  end

  # One possibility in the header is a record of allow like one in the block, so that who may is read in one place.
  def test_a_possibility_says_who_else_gets_it_and_whether_it_always_holds
    actions = shop(<<~'SPEC')["actions"].to_h { [it["name"], it] }
      define :sale, "what somebody bought", in: :till
      define :poster, "a poster in the window"
      action :sell, "to sell", creates: :sale, by: :junior
      action :look, "to look at the sales", reads: :sale do
        allow :senior, also_outside: true, because: "the senior closes the shop", about: :till
        allow :clerk, unless: "it is noon"
      end
      action :hang, "to hang a poster", creates: :poster, by: [:junior, :senior]
      action :drop, "to drop a poster", deletes: :poster, by: :clerk, if: "it is torn"
    SPEC
    seen = actions.transform_values { |action| action["allow"].map { it.values_at("who", "heirs", "also_outside", "always") } }
    assert_equal({ "sell" => [[["junior"], ["senior"], false, false]],
                   "look" => [[["senior"], [], true, false], [["clerk"], %w[junior senior], false, false]],
                   "hang" => [[%w[junior senior], [], false, true]],
                   "drop" => [[["clerk"], %w[junior senior], false, false]] }, seen)
    assert_equal [["junior"], actions["sell"]["at"]], [actions["sell"]["by"], actions["sell"]["allow"].first["at"]]
    assert_equal({ "who" => ["senior"], "heirs" => [], "if" => [], "unless" => [], "also_outside" => true,
                   "bare" => true, "always" => false, "because" => "the senior closes the shop", "about" => ["till"], "area" => nil,
                   "at" => { "file" => "main.rb", "line" => 13, "last_line" => 13 } }, actions["look"]["allow"].first)
  end

  # A gate, also_outside: and a condition, each with and without the others: always is true where `who` prints "no
  # conditions" and nowhere else. Without a gate also_outside: does not load, so that pair is not here.
  def test_always_and_the_words_of_who_agree_on_the_gate
    book = load(<<~'SPEC')
      define :sale, "what somebody bought", in: :till
      action :look, "to look at the sales", reads: :sale do
        allow :junior
        allow :junior, also_outside: true
        allow :senior, if: "it is noon"
        allow :senior, if: "it is noon", also_outside: true
      end
      action :open, "to open a till", creates: :till do
        allow :junior
        allow :senior, unless: "it is noon"
      end
      action :read_sale, "to read a sale", reads: :sale, by: :junior, also_outside: true
    SPEC
    always = read(book)["actions"].to_h { |action| [action["name"], action["allow"].map { it["always"] }] }
    assert_equal({ "look" => [false] * 4, "open" => [true, false], "read_sale" => [false] }, always)
    assert_equal ["only if they belong to :till: they are :clerk", "also if they do not belong to :till",
                  "if it is noon; only if they belong to :till: they are :clerk",
                  "if it is noon; also if they do not belong to :till"], said_of(book, :look)
    assert_equal ["no conditions", "unless it is noon"], said_of(book, :open)
    [book, *BOOKS.values].each do |each_book|
      read(each_book)["actions"].each do |action|
        rows = action["allow"].flat_map { |row| row["who"].map { row["always"] } }
        assert_equal said_of(each_book, action["name"].to_sym).map { it.start_with?("no conditions") }, rows, action["name"]
      end
    end
  end

  def test_an_event_has_no_word_on_who_may
    event = named(read(BOOKS[:campfire])["events"], "webhook_answers")
    assert_equal %w[name text word touches entity from to via effects because about area at], event.keys
    assert_equal ["creates", "message", 1], [*event.values_at("touches", "entity"), event["effects"].size]
  end

  def test_every_place_and_thing_is_there_with_where_it_lives_and_whose_it_is
    BOOKS.each_value do |book|
      data = read(book)["entities"]
      assert_equal book.lines(:place, :define).map { [it.word.to_s, it.name.to_s, it.text] },
                   data.map { it.values_at("word", "name", "text") }
      data.each do |entity|
        prose = book.about(entity["name"].to_sym)
        assert_equal !entity["place"].nil?, prose.include?("\nAccess: only those who belong to :#{entity["place"]} ")
        assert_equal entity["in"].any?, prose.include?("\nWhere it lives (in:): #{syms(entity["in"])}")
      end
    end
    entities = read(BOOKS[:campfire])["entities"].to_h { [it["name"], it] }
    assert_equal ["conversation", ["room"], "room", "rooms"], entities["message"].values_at("area", "in", "place", "place_area")
    assert_equal ["conversation", ["message"], "room", "rooms"], entities["boost"].values_at("area", "in", "place", "place_area")
    assert_equal [[], nil, nil], entities["room"].values_at("in", "place", "place_area"), "a place does not live in itself"
    assert_equal ["user"], entities["membership"]["of"]
    door = entities["room"]["accessed_by"].first
    assert_equal [%w[member bot], "membership", 4], [*door.values_at("who", "through"), door["at"]["line"]]
  end

  def test_an_entity_says_its_kinds_its_life_its_features_and_its_flags
    entities = read(BOOKS[:campfire])["entities"].to_h { [it["name"], it] }
    at = { "file" => "rooms.rb", "line" => 5, "last_line" => 7 }
    assert_equal %w[open closed direct], entities["room"]["kinds"].map { it["name"] }
    assert_equal({ "name" => "closed", "text" => "only the people chosen by whoever manages the room belong to it",
                   "because" => nil, "about" => [], "at" => at },
                 entities["room"]["kinds"][1])
    membership = entities["membership"]
    feature = membership["features"].first
    assert_equal [[], "involvement"], [membership["states"], feature["name"]]
    assert_equal [["mentions", true], ["everything", false], ["nothing", false], ["invisible", false]],
                 feature["values"].map { it.values_at("name", "initial") }
    assert_equal "no notifications", feature["values"][2]["text"]
    assert_equal %w[unread present], membership["flags"].map { it["name"] }
    start = membership["starts_as"].first
    assert_equal ["everything", [{ "entity" => "room", "values" => [{ "name" => "direct", "sort" => "kind" }] }], []],
                 start.values_at("value", "if", "unless")
    invoice = named(read(BOOKS[:accounting])["entities"], "invoice")
    assert_equal [["draft", true], ["issued", false], ["paid", false]],
                 invoice["states"].map { it.values_at("name", "initial") }
    assert_equal [["one", "buyer", "the buyer", "customer", "customer", false, "link"],
                  ["many", "lines", "the lines: what was sold, the net price and the VAT rate", nil, nil, false, "info"]],
                 invoice["links"].map { it.values_at("word", "name", "text", "is", "target", "optional", "sort") }
    company = named(read(BOOKS[:accounting])["entities"], "company")
    assert_equal [["owner", nil, nil, "owner", "link"]],
                 company["links"].map { it.values_at("name", "text", "is", "target", "sort") }
  end

  def test_an_actor_says_what_an_entity_says
    user = named(read(BOOKS[:campfire])["actors"], "user")
    assert_equal [["name", false], ["description", true], ["avatar", true]], user["links"].map { it.values_at("name", "optional") }
    assert_equal [["active", nil, true], ["deactivated", nil, false], ["banned", nil, false]],
                 user["states"].map { it.values_at("name", "text", "initial") }
    assert_equal [["deactivate", ["active"], ["deactivated"]], ["ban", ["active"], ["banned"]], ["unban", ["banned"], ["active"]]],
                 user["moves"].map { [it["moved_by"]["name"], *it.values_at("from", "to")] }
    assert_equal %w[ban change_credentials change_role deactivate edit_bot edit_profile reset_bot_key reset_password unban],
                 user["touching"]["changes"].map { it["name"] }.sort
  end

  # Against `about`: as many for each verb as it prints, and against the drawing: the same moves.
  def test_what_touches_an_entity_and_moves_it_is_what_the_prose_and_the_drawing_say
    BOOKS.each_value do |book|
      read(book).values_at("actors", "entities").flatten.each do |entity|
        prose = book.about(entity["name"].to_sym)
        assert_equal Vademecum::CRUD.map(&:to_s), entity["touching"].keys
        entity["touching"].each do |verb, found|
          row = prose[/^#{Regexp.escape(Vademecum::Book::WHO[verb.to_sym])}: (.*)$/, 1]
          names = found.map { "#{"effect of " if it["said_by"] == "effect"}:#{it["name"]}" }
          assert_equal names, row.scan(/(?:\A|; )((?:effect of )?:\w+)/).flatten, "#{entity["name"]} #{verb}"
        end
        drawn = book.draw(:states, entity["name"].to_sym).lines.filter_map do
          it.match(/\A  (?:s_)?(\w+) --> s_(\w+): (\w+)/)&.captures
        end
        moves = entity["moves"].flat_map do |move|
          (move["from"].empty? ? ["any"] : move["from"]).product(move["to"]).map { [*it, move["moved_by"]["name"]] }
        end
        assert_equal drawn.sort, moves.uniq.sort, entity["name"]
      end
    end
  end

  # What the drawing cannot say: which statement moves it, and its conditions.
  def test_a_move_carries_the_statement_that_says_it
    data = shop(<<~'SPEC')
      define :sale, "what somebody bought", in: :till do
        states :open, :closed, :void
        states :mood, "how it went", :good, :bad
        starts_as :closed
      end
      action :sell, "to sell", creates: :sale, by: :clerk
      action :close, "to close", changes: :sale, to: :closed, by: :clerk, if: :open, unless: "it is noon"
      action :count, "to count the money", changes: :till, by: :clerk do
        effect "the sale is void", changes: :sale, to: :void, if: { sale: [:open, :closed] }, because: "it was wrong"
        effect "it went badly", changes: :sale, to: :bad
      end
      event :night, "night falls", changes: :sale, to: :closed
    SPEC
    sale = data["entities"].last
    assert_equal [["open", false], ["closed", true], ["void", false]], sale["states"].map { it.values_at("name", "initial") }
    close, void, night = sale["moves"]
    assert_equal 3, sale["moves"].size, "a value of a feature is no move of the life"
    assert_equal [["open"], ["closed"], { "word" => "action", "name" => "close" }, "action", [term("open", "state", "sale")],
                  [{ "text" => "it is noon" }]], close.values_at("from", "to", "moved_by", "said_by", "if", "unless")
    assert_equal [%w[open closed], ["void"], { "word" => "action", "name" => "count" }, "effect", "it was wrong", 17],
                 [*void.values_at("from", "to", "moved_by", "said_by", "because"), void["at"]["line"]]
    assert_equal [[], { "word" => "event", "name" => "night" }, "event"], night.values_at("from", "moved_by", "said_by")
    assert_equal [["action", "close", "action", 15], ["action", "count", "effect", 17], ["action", "count", "effect", 18],
                  ["event", "night", "event", 20]],
                 sale["touching"]["changes"].map { [*it.values_at("word", "name", "said_by"), it["at"]["line"]] }
  end

  # Every statement of both examples, and of a spec that says every word, by its file and lines.
  def test_nothing_said_is_lost
    words = in_a_directory("main.rb" => EVERY, "stalls.rb" => %(area :stalls, "what is sold"\neffect :pitch, "a stall opens"\n)) do |dir|
      book = Vademecum.load(dir)
      assert_empty lost(book)
      book.said.map(&:word).uniq
    end
    assert_empty Vademecum::WORDS - words, "words the spec above does not say"
    BOOKS.each { |name, book| assert_empty lost(book), name }
  end

  def test_a_rule_carries_its_formula_as_written_and_its_examples
    vat = read(BOOKS[:accounting])["rules"].first
    assert_equal ["vat", "the VAT amount on an invoice line", "the VAT act", ["invoice"]],
                 vat.values_at("name", "text", "source", "about")
    assert_equal ["formula ->(net:, rate:) { (net * rate).round(2) }"], vat["formulas"].map { it["text"] }
    assert_equal [{ "net" => { "rational" => [99, 100] }, "rate" => { "rational" => [23, 100] } }, { "rational" => [23, 100] }],
                 vat["examples"].last.values_at("inputs", "gives")
  end

  def test_a_formula_over_several_lines_is_there_whole_and_an_example_keeps_its_reason
    rule = shop(<<~'SPEC')["rules"].first
      rule :price, "what a cart costs", about: :till do
        formula ->(items:) {
          items * 2   # two — for each
        }
        example items: 3, gives: 6, because: "the owner said so", about: :till
      end
    SPEC
    assert_equal "formula ->(items:) {\n    items * 2   # two — for each\n  }", rule["formulas"].first["text"]
    assert_equal [10, 12], rule["formulas"].first["at"].values_at("line", "last_line")
    assert_equal [{ "items" => 3 }, 6, "the owner said so", ["till"]],
                 rule["examples"].first.values_at("inputs", "gives", "because", "about")
    assert_nil rule["source"]
  end

  def test_limits_and_settings
    data = shop(<<~'SPEC')
      limit :tries, "tries at the lock", 0.5r, :attempts, per: [3, :minutes], about: :till
      limit :size, "a note", 16, :characters
      setting :credit, "customers may pay later", by: :senior, default: false
      setting :rate, "what a day costs", default: 1.5r
      setting :sign, "what the sign says"
      setting :mark, "what the mark says", default: nil
    SPEC
    assert_equal [[{ "rational" => [1, 2] }, "attempts", { "amount" => 3, "unit" => "minutes" }], [16, "characters", nil]],
                 data["limits"].map { it.values_at("amount", "unit", "per") }
    assert_equal [[["senior"], false, true], [[], { "rational" => [3, 2] }, true], [[], nil, false], [[], nil, true]],
                 data["settings"].map { it.values_at("by", "default", "default_stated") }
  end

  def test_every_question_is_there
    BOOKS.each_value do |book|
      assert_equal book.lines(:question).map { [it.text, it.opts[:recommended], it.opts[:assumed]] },
                   read(book)["questions"].map { it.values_at("text", "recommended", "assumed") }
    end
  end

  # Bytes that are no UTF-8 are refused in the spec, so only the name of a file may hold them: there they are replaced,
  # as json would stop at them.
  def test_the_name_of_a_file_that_is_not_utf_8_never_stops_the_document
    in_a_directory("main.rb" => SHOP) do |dir|
      File.write(File.join(dir.b, "od\xFFd.rb".b), %(rule :odd, "it is odd"\n))
      book = Vademecum.load(dir)
      assert_equal "od\uFFFDd.rb", JSON.parse(book.data)["rules"].first["at"]["file"]
      assert_includes book.about(:odd), ":odd — rule (od\uFFFDd.rb:1)"
    end
  end

  # Against the drawing: the arrows from its start, and the notes at what nothing leads to.
  def test_where_a_life_starts_and_what_nothing_leads_to_are_what_the_drawing_shows
    BOOKS.each_value do |book|
      read(book).values_at("actors", "entities").flatten.each do |entity|
        drawn = book.draw(:states, entity["name"].to_sym)
        assert_equal drawn.scan(/^  \[\*\] --> s_(\w+)/).flatten, entity["starts"], entity["name"]
        assert_equal drawn.scan(/^  note right of s_(\w+): nothing leads here/).flatten, entity["lost"], entity["name"]
      end
    end
  end

  # What `about` says after "Starts as", "These live in it or are its" and "These point at it".
  # By hand, not against the prose, which takes them from the same place: the area of the story, then those of its
  # scenarios, then those of the actions of their steps.
  def test_the_areas_of_a_story_are_its_own_its_scenarios_and_those_of_its_steps
    data = read(BOOKS[:campfire])
    { "ask_bot" => %w[bots conversation], "read_conversation" => %w[conversation rooms],
      "talk_from_profile" => %w[rooms identity] }.each do |name, areas|
      assert_equal areas, named(data["scenarios"], name)["areas"], name
    end
    { "from_install_to_first_chat" => %w[setup conversation identity],
      "an_ordinary_day" => %w[identity conversation notifications rooms search] }.each do |name, areas|
      assert_equal areas, named(data["journeys"], name)["areas"], name
    end
    assert_empty read(BOOKS[:accounting])["scenarios"].flat_map { it["areas"] }
  end

  # The order of the spec, and what a line says besides if:, each by hand.
  def test_rules_nevers_and_what_only_unless_or_an_effect_says_are_there_in_order
    data = shop(<<~'SPEC')
      define :sale, "what somebody bought", in: :till do
        states :open, :closed
        starts_as :closed, unless: "it is noon"
      end
      action :sell, "to sell", creates: :sale, by: :junior, also_outside: true
      action :close, "to close a sale", changes: :sale, by: :clerk do
        never if: "it rains", unless: "there is a roof"
        never unless: :open
        never if: "it snows"
        effect "the sale is closed", changes: :sale, to: :closed
      end
      scenario :serve, :clerk, "to serve somebody" do
        step :clerk, :close
      end
      rule :first, "the first rule", about: :sale
      rule :second, "the second rule", about: :sale
      limit :third, "sales in a day", 9, :requests, about: :sale
    SPEC
    sell, close = data["actions"]
    never = [[[{ "text" => "it rains" }], [{ "text" => "there is a roof" }]], [[], [term("open", "state", "sale")]],
             [[{ "text" => "it snows" }], []]]
    step = data["scenarios"].first["steps"].first
    assert_equal [never, never], [close, step].map { |held| held["never"].map { it.values_at("if", "unless") } }
    assert_equal [["closed"], ["closed"]], [close, step].map { it["effects"].first["to"] }
    assert_equal [true, true], [sell["also_outside"], sell["allow"].first["also_outside"]]
    assert_equal [["closed", [], [{ "text" => "it is noon" }]]],
                 named(data["entities"], "sale")["starts_as"].map { it.values_at("value", "if", "unless") }
    assert_equal %w[first second], data["rules"].map { it["name"] }
    assert_equal %w[first second third], data["scenarios"].first["along"]["rules"]
  end

  def test_what_an_action_creates_it_as_what_it_holds_and_what_points_at_it
    book = load(<<~'SPEC')
      define :sale, "what somebody bought", in: :till, of: :clerk do
        states :open, :closed, :void, :gone
        states :mood, "how it went", :good, :bad
        starts_as :void, if: "it is noon"
        one :clerk
      end
      define :receipt, "a slip of paper", in: :sale do
        one :origin, "the sale it is for", is: :sale
      end
      action :sell, "to sell", creates: :sale, by: :clerk, if: [:closed, :bad]
    SPEC
    data = read(book)
    sale, clerk = named(data["entities"], "sale"), data["actors"].first
    assert_equal [%w[open void closed], %w[gone]], [sale["starts"].sort_by { %w[open void closed].index(it) }, sale["lost"]]
    at = { "file" => "main.rb", "line" => 18, "last_line" => 18 }
    assert_equal [{ "value" => "closed", "action" => "sell", "at" => at }, { "value" => "bad", "action" => "sell", "at" => at }],
                 sale["created_as"]
    assert_includes book.about(:sale), ":closed (:sell may create it so); :bad (:sell may create it so)"
    assert_equal [%w[define receipt]], sale["holds"].map { it.values_at("word", "name") }
    assert_equal [["receipt", "one", "origin"]], sale["linked"].map { it.values_at("entity", "word", "name") }
    assert_equal [["sale"], [%w[sale one clerk]]],
                 [clerk["holds"].map { it["name"] }, clerk["linked"].map { it.values_at("entity", "word", "name") }]
    BOOKS.each_value do |book|
      read(book).values_at("actors", "entities").flatten.each do |entity|
        prose = book.about(entity["name"].to_sym)
        assert_equal syms(entity["holds"].map { it["name"] }), prose[/^These live in it or are its: (.*)$/, 1].to_s
        links = entity["linked"].map { ":#{it["entity"]} (#{it["word"]} :#{it["name"]})" }
        assert_equal links.join(", "), prose[/^These point at it: (.*)$/, 1].to_s
      end
    end
  end

  # What waits, in the order of `status`: a question once, with the marked scenarios it stands along the way of.
  def test_status_is_what_waits
    book = load(<<~'SPEC')
      define :sale, "what somebody bought", in: :till
      define :poster, "a poster"
      action :sell, "to sell", creates: :sale, by: :clerk
      action :hang, "to hang", creates: :poster, by: :clerk
      scenario :serve, :clerk, "to serve somebody", status: :in_progress do
        step :clerk, :sell
      end
      scenario :decorate, :clerk, "to make it nice", status: :draft do
        step :clerk, :hang
      end
      question "Is it nice?", about: :shop
      question "Which wall?", about: :poster, recommended: "the left one", because: "it is empty"
      question "Who counts?", about: [:sale, :poster], assumed: "the clerk"
    SPEC
    status, prose = read(book)["status"], book.status
    assert_equal %w[assumed questions in_progress drafts], status.keys
    assert_equal [["Who counts?", ["serve"], ["decorate"]]],
                 status["assumed"].map { it.values_at("text", "in_progress", "drafts") }
    assert_equal [["Which wall?", [], ["decorate"], "the left one", "it is empty"], ["Is it nice?", [], [], nil, nil]],
                 status["questions"].map { it.values_at("text", "in_progress", "drafts", "recommended", "because") }
    assert_equal [["serve", "clerk", "to serve somebody", ["Who counts?"], 13]],
                 status["in_progress"].map { [*it.values_at("name", "hero", "text"), it["questions"].map { |q| q["text"] },
                                              it["at"]["line"]] }
    assert_equal [["decorate", ["Which wall?", "Who counts?"]]],
                 status["drafts"].map { [it["name"], it["questions"].map { |q| q["text"] }] }
    places = [*status["assumed"], *status["questions"]].map { prose.index(it["text"]) }
    assert_equal places.sort, places, "in the order the prose has them"
    BOOKS.each_value do |book|
      asked = read(book)["status"].values_at("assumed", "questions").flatten
      assert_equal book.lines(:question).size, asked.size
      assert_includes book.status, "Open questions: #{asked.size}"
    end
  end

  def test_gaps_hold_every_kind_in_order_with_what_was_found
    BOOKS.each_value do |book|
      gaps, prose = read(book)["gaps"], book.gaps_report
      assert_equal Vademecum::GAPS.map { |kind, label| [kind.to_s, label] }, gaps.map { it.values_at("kind", "label") }
      assert_equal book.gaps.size, gaps.sum { it["found"].size }
      gaps.each do |kind|
        assert_includes prose, "\n#{kind["label"]} (#{kind["found"].size})"
        kind["found"].each { assert_includes prose, "\n  :#{it["name"]} — #{it["detail"]}   (#{it["at"]["file"]}:#{it["at"]["line"]})" }
      end
      assert_equal prose.scan("      question about this name: ").size, gaps.sum { |kind| kind["found"].sum { it["questions"].size } }
    end
    door = shop("question \"Who may count it?\", about: :till\n")["gaps"].find { it["kind"] == "open_door" }
    assert_equal [["till", ["Who may count it?"]]], door["found"].map { [it["name"], it["questions"].map { |q| q["text"] }] }
  end

  # docs/data.md, record by record: each kind of record has the keys that its own table or row names, no fewer and no
  # more, so a new key is not taken for one that another record has. The test files named here give the keys of covered
  # that need a marker the spec does not know.
  def test_the_guide_names_the_keys_of_every_record
    scenarios, cases = [%i[open zzz fresh], ["pitch.chief.maybe.refused"]].map do |all|
      all.map { Vademecum::Tests::Marker.new(name: it, file: "test/a_test.rb", line: 1) }
    end
    found = Vademecum::Tests.away("./x", :below).with(scenarios:, cases:)
    every = in_a_directory("main.rb" => EVERY) { JSON.parse(Vademecum.load(it).data(found)) }
    seen  = [every, *BOOKS.each_value.map { read(it) }].flat_map { records(it) }
                                                       .group_by { |path, _| path.last(2).join("/") }
    wrong = seen.filter_map do |path, all|
      keys = all.flat_map(&:last).uniq
      kept = all.map(&:last).reduce(:&)
      said = in_the_guide(*path.split("/"))
      next if said.nil? ? keys.empty? : (keys - said.all).empty? && (said.always - kept).empty?

      "#{path}: the document has #{keys.sort}, the guide #{said&.all&.sort.inspect}"
    end
    assert_empty wrong
    assert_operator seen.size, :>=, 60, seen.keys.inspect
  end

  # A line without a condition has no term, and is a plain yes for who and the table.
  def test_a_line_without_a_condition_has_no_term
    rows = ["", ", if: :open"].map do |written|
      shop("define :sale, \"a sale\", in: :till do\n  states :open, :closed\nend\n" \
           "action :sweep, \"to sweep\", on: :sale, by: :clerk#{written}\n")["actions"].first["allow"].first
    end
    assert_equal [[[], [], true], [[term("open", "state", "sale")], [], false]],
                 rows.map { it.values_at("if", "unless", "bare") }
    said = guide[/^### Conditions$(.*?)^`sort` says/m, 1]
    assert_match(/`\[\]` means that\s+there is no condition.*?`bare`/m, said)
  end

  # Every form of a condition that a document holds is one of those the guide shows.
  def test_the_guide_shows_every_form_of_a_condition
    forms = guide[/^### Conditions$(.*?)^`sort` says/m, 1].scan(/^- `(\{.*?\})`:/).flatten.map { JSON.parse(it) }
    assert_equal [%w[name sort entity], %w[text], %w[entity values]], forms.map(&:keys)
    assert_equal %w[name sort], forms[2]["values"].first.keys
    tags = guide[/^### Free values$(.*?)^## /m, 1].scan(/^- `(\{.*?\})`/).flatten.map { JSON.parse(it).keys }
    assert_equal [%w[rational], %w[name], %w[hash], %w[ruby], %w[ruby]], tags
  end

  def test_names_are_a_list_of_strings
    assert_equal [[], ["a"], %w[a b]], [nil, :a, %i[a b]].map { Plain.names(it) }
  end

  def test_a_condition_is_a_list_of_terms
    terms = ->(value) { Plain.terms(value) { |name, other| { sort: "state", entity: other&.to_s || "of_#{name}" } } }
    assert_equal [], terms.(nil)
    assert_equal [{ name: "issued", sort: "state", entity: "of_issued" }], terms.(:issued)
    assert_equal [{ text: "it rains" }, { name: "own", sort: "state", entity: "of_own" }], terms.(["it rains", :own])
    state = ->(name) { { name:, sort: "state" } }
    assert_equal [{ entity: "invoice", values: [state.("issued"), state.("paid")] },
                  { entity: "user", values: [state.("active")] }],
                 terms.({ invoice: %i[issued paid], user: :active })
  end

  # One of each sort, next to the words that who has for it: both come from one decision.
  def test_a_name_in_a_condition_says_what_it_is_and_whose
    book = load(<<~'SPEC')
      setting :credit, "a customer may pay later", by: :senior, default: false
      define :sale, "what somebody bought", in: :till, of: :clerk do
        kinds small: "a few things", big: "a cart full"
        states :open, :closed
        states :payment, "how it is paid", cash: "in coins", card: "by card"
        flag :late, "it was made after hours"
      end
      action :sell, "to sell", creates: :sale, by: :clerk
      action :praise, "to praise a clerk", on: :clerk, by: :clerk, if: :junior
      action :undo, "to undo a sale", deletes: :sale do
        allow :junior, if: [:open, :small, :card, :late]
        allow :senior, if: [:credit, :creator], unless: :own
      end
    SPEC
    undo, praise = %w[undo praise].map { named(read(book)["actions"], it)["allow"] }
    assert_equal [term("open", "state", "sale"), term("small", "kind", "sale"), term("card", "value", "sale"),
                  term("late", "flag", "sale")], undo[0]["if"]
    assert_equal [[term("credit", "setting"), term("creator", "fixed")], [term("own", "fixed")]],
                 undo[1].values_at("if", "unless")
    assert_equal [term("junior", "role", "clerk")], praise[0]["if"]
    prose = book.who(:undo)
    ["if :sale is :open; if :sale is :small; if :sale is :card; if :sale is :late",
     "if the setting :credit is on; if they created it themselves (:sell); unless :sale is theirs (of:)"]
      .each { assert_includes prose, it }
  end

  # The reason of a line of kinds or states stands with each value it lists, and with a feature itself.
  def test_a_kind_a_state_and_a_value_carry_the_reason_of_their_line
    sale = lambda do |said|
      shop(<<~SPEC)["entities"].last
        define :sale, "what somebody bought", in: :till do
          kinds :small, :big#{said}
          states open: "not paid", closed: "paid"#{said}
          states :wrap, "how it is packed", :plain, festive: "in paper"#{said}
        end
      SPEC
    end
    plain, told = sale.(""), sale.(', because: "the owner asks", about: [:till, :clerk]')
    all = ->(entity) { [*entity["kinds"], *entity["states"], *entity["features"], *entity["features"][0]["values"]] }
    assert_equal %w[small big open closed wrap plain festive], all.(told).map { it["name"] }
    assert_equal [[nil, []]], all.(plain).map { it.values_at("because", "about") }.uniq
    assert_equal [["the owner asks", %w[till clerk]]], all.(told).map { it.values_at("because", "about") }.uniq
    assert_equal ["closed"], told["lost"]
    assert_equal({ "name" => "open", "text" => "not paid", "because" => nil, "about" => [], "initial" => true,
                   "at" => { "file" => "main.rb", "line" => 11, "last_line" => 11 } }, plain["states"].first)
  end

  # The loader refuses what is none of the forms of a condition, so no term is a free value, whatever is written.
  def test_no_condition_is_a_free_value
    sale = "define :sale, \"what somebody bought\", in: :till do\n  states :open, :closed\nend\n"
    ["nil", "5", "true", "{}", "[[:open]]", "[:open, { [:sale, :till] => :open }]", "{ [:clerk] => 5 }", "{ sale: nil }",
     "{ sale: [] }"].each do |written|
      error = assert_raises(Vademecum::Error, written) do
        shop("#{sale}action :ring_up, \"to ring up\", reads: :sale, by: :clerk, if: #{written}\n")
      end
      assert_match(/\Amain\.rb:\d+: .*condition/, error.message, written)
    end
    assert_match(/No term is a free value/, guide[/^### Conditions$(.*?)^`sort` says/m, 1])
  end

  # The reason of a line is not the sentence of a value that happens to be called because.
  def test_a_state_called_because_has_no_sentence_but_the_reason_of_its_line
    sale = shop(<<~'SPEC')["entities"].last
      define :sale, "what somebody bought", in: :till do
        states :because, :draft, because: "why"
      end
    SPEC
    assert_equal [["because", nil, "why"], ["draft", nil, "why"]],
                 sale["states"].map { it.values_at("name", "text", "because") }
  end

  # The loader refuses if: on a step outside the system, whatever stands there, so if in its record is always empty.
  def test_a_step_outside_the_system_is_taken_for_nothing
    idle = "scenario :idle, :clerk, \"to wait\" do\n  step :clerk, \"waits\"%s\nend\n"
    assert_equal [], shop(format(idle, ""))["scenarios"][0]["steps"][0]["if"]
    [":open", ":foo", "5", "nil", "\"it rains\"", "{ till: [:foo] }", "[:open, 5]"].each do |written|
      error = assert_raises(Vademecum::Error, written) { shop(format(idle, ", if: #{written}")) }
      assert_includes error.message, "if: means nothing on a step outside the system", written
    end
  end

  # Whatever a spec that loads may say, the document is made and is JSON: a parser with the usual limit of depth
  # reads it.
  def test_no_value_of_a_spec_ends_the_document
    ['[].tap { it << it }', '{}.tap { it[:a] = it }', '4000.times.inject(1) { |all, _| [all] }',
     '4000.times.inject(1) { |all, _| { a: all } }', '"abc".dup.force_encoding("Emacs-Mule")', "Float::NAN"].each do |written|
      more = "setting :rate, \"what a day costs\", default: #{written}\n"
      more += "rule :price, \"what it costs\", source: #{written} do\n  formula ->(a:) { 1 }\n  example a: [#{written.sub("Float::NAN", "1")}], " \
              "gives: 1\nend\n"
      made, rate, clerk = in_a_directory("main.rb" => SHOP + more) do |dir|
        book = Vademecum.load(dir)
        [book.data, book.about(:rate), book.about(:clerk)]
      end
      assert JSON.parse(made)["settings"], written
      assert_includes rate, "default: ", "#{written}: the answers in prose have the same free values"
      assert_includes clerk, ":clerk — actor", "#{written}: also those that look for a name in them"
    end
    Encoding.list.each { |encoding| assert_equal Encoding::UTF_8, Plain.text("abc".dup.force_encoding(encoding)).encoding }
    assert_equal ["abc", "a\u{FFFD}", "\u{FFFD}b"],
                 [*["abc", "a\xFF"].map { it.dup.force_encoding("UTF-7") }, "\xFFb".b].map { Plain.text(it) }
  end

  # In a free value an object is always a tag: one key, which says what the value is.
  def test_an_object_in_a_free_value_is_a_tag_with_one_key
    data = shop(<<~'SPEC')
      setting :a, "a", default: { name: "days", till: [1r, { 2 => :x }], 1 => Float::INFINITY }
      rule :price, "what it costs" do
        formula ->(of:, at:) { 1 }
        example of: { name: "days" }, at: 0.5r, gives: 1
      end
    SPEC
    example = data["rules"].first["examples"].first
    assert_equal({ "of" => { "hash" => [[{ "name" => "name" }, "days"]] }, "at" => { "rational" => [1, 2] } }, example["inputs"])
    tags = lambda do |value|
      case value
      when Hash  then [value.keys, *value.values.flat_map(&tags)]
      when Array then value.flat_map(&tags)
      else []
      end
    end
    seen = [data["settings"].first["default"], *example["inputs"].values].flat_map(&tags)
    assert_equal [["hash"], ["name"], ["rational"], ["ruby"]], seen.uniq.sort
  end

  # What a formula gives may be any object, and an error shows it: nothing in it is an address in memory.
  def test_an_object_without_a_text_of_its_own_is_its_class
    plain = Class.new { def initialize = @a = 1 }
    held  = Struct.new(:a)
    assert_equal({ ruby: "#<Object>" }, Plain.value(Object.new))
    assert_equal [{ ruby: "#<#<Class>>" }, { ruby: "#<struct a=#<Object>>" }], Plain.value([plain.new, held.new(Object.new)])
    others = [-> { 1 }, Class.new, 1.method(:+).unbind, Set[Object.new], Object.new.method(:inspect)]
    refute_match(/0x/, Plain.value(others).to_s)
    assert_equal({ ruby: "#<BasicObject>" }, Plain.value(BasicObject.new))
  end

  # Whichever way an object refuses, also one that is no StandardError, or that would end the program without a word.
  def test_an_object_that_refuses_to_show_itself_is_its_class
    ['raise("no")', "raise(NotImplementedError)", "raise(LoadError)", "exit", "abort", "inspect"].each do |refusal|
      odd = "Class.new { def inspect = #{refusal} }.new"
      { "setting :rate, \"what a day costs\", default: #{odd}\n" => "holds #<#<Class>>, an object of Ruby",
        "rule :x, \"x\" do\n  formula ->(a:) { #{odd} }\n  example a: 1, gives: 1\nend\n" => "gives #<#<Class>>, but" }
        .each do |more, said|
        assert_includes assert_raises(Vademecum::Error, refusal) { shop(more) }.message, said
      end
    end
  end

  def test_a_value_that_holds_itself_or_is_too_deep_stops_at_a_tag
    itself = [1].tap { it << it }
    around = { a: 1 }.tap { it[:b] = [it] }
    assert_equal [1, { ruby: "[...]" }], Plain.value(itself)
    assert_includes Plain.value(around).to_s, { ruby: "{...}" }.to_s
    twice = [1]
    assert_equal [[1], [1]], Plain.value([twice, twice]), "the same list next to itself does not hold itself"
    deep = ->(levels) { levels.times.inject(1) { |all, _| [all] } }
    assert_equal deep.(Plain::DEPTH), Plain.value(deep.(Plain::DEPTH))
    cut = (Plain::DEPTH - 1).times.inject([{ ruby: "[...]" }]) { |all, _| [all] }
    assert_equal cut, Plain.value(deep.(Plain::DEPTH + 1))
  end

  # Each against the statement that introduces the name.
  def test_every_name_in_a_condition_of_the_examples_has_its_sort
    seen = BOOKS.values.flat_map do |book|
      terms(read(book)).each do |term|
        name, entity = term.values_at("name", "entity").map { it&.to_sym }
        local = book.locals(name).find { it.owner == entity }
        found = local&.sort || (book.sort(name) unless Vademecum::FIXED.include?(name)) || :fixed
        assert_equal found.to_s, term["sort"], term.inspect
        assert_equal %w[setting fixed].include?(term["sort"]), entity.nil?, term.inspect
      end.map { it["sort"] }
    end
    assert_operator seen.uniq.size, :>=, 4, seen.tally.inspect
  end

  def test_a_free_value_keeps_what_it_is
    { nil => nil, true => true, false => false, 7 => 7, 0.5 => 0.5, "seven" => "seven", 23/100r => { rational: [23, 100] },
      :days => { name: "days" }, [1r, :days] => [{ rational: [1, 1] }, { name: "days" }],
      (1/2r..1/3r) => { ruby: "0.5r..1/3r" }, 1/3r => { rational: [1, 3] },
      { net: 1r, "of" => [:a] } => { hash: [[{ name: "net" }, { rational: [1, 1] }], ["of", [{ name: "a" }]]] },
      { name: "days" } => { hash: [[{ name: "name" }, "days"]] }, {} => { hash: [] },
      { 1 => 2, "1" => 3, "1": 4 } => { hash: [[1, 2], ["1", 3], [{ name: "1" }, 4]] },
      (1..2) => { ruby: "1..2" }, Float::INFINITY => { ruby: "Infinity" } }.each do |given, plain|
      plain.nil? ? assert_nil(Plain.value(given)) : assert_equal(plain, Plain.value(given))
    end
    assert_match(/\A#<Proc/, Plain.value(-> { 1 })[:ruby])
  end

  # A break in a name is a space where the statement names something; a free value is nobody's name, and stays.
  def test_a_line_break_in_a_name_stays_only_in_a_free_value
    rules = %(rule :"b\\nc", "r" do\n  formula ->(a:) { a }\n  example a: :"d\\ne", gives: :"d\\ne"\nend\n)
    more = %(setting :"a\\nb", "s", default: [:"d\\ne", { "f\\ng": 1 }]\n#{rules})
    document = in_a_directory("main.rb" => SHOP + more) { JSON.parse(Vademecum.load(it).data) }
    setting, rule = document["settings"].last, document["rules"].last
    assert_equal ["a b", "b c"], [setting["name"], rule["name"]]
    assert_equal [{ "name" => "d\ne" }, { "hash" => [[{ "name" => "f\ng" }, 1]] }], setting["default"]
    assert_equal [{ "name" => "d\ne" }] * 2, rule["examples"].first.then { [it["inputs"]["a"], it["gives"]] }
    guide = File.read(File.join(__dir__, "..", "docs", "data.md"), encoding: Encoding::UTF_8).split.join(" ")
    assert_includes guide, "A line break in a name is a space, but in a [free value](#free-values) a name stays exactly as written."
  end

  def test_a_position_is_the_file_below_the_spec_and_its_lines
    book = BOOKS[:campfire]
    assert_equal({ file: "rooms.rb", line: 3, last_line: 8 }, Vademecum::Records.new(book).position(book.intro(:room)))
  end

  private
    def read(book) = JSON.parse(book.data)
    def named(records, name) = records.find { it["name"] == name }
    # What `who` says after each name.
    def said_of(book, action)
      book.who(action)[/^Who may:\n(.*?)^(?:Never|Nobody else)/m, 1].scan(/^  :.*?  (\S.*?)   \(\w+\.rb:/).flatten
    end

    def syms(names) = names.map { ":#{it}" }.join(", ")

    def term(name, sort, entity = nil) = { "name" => name, "sort" => sort, "entity" => entity }

    # The terms with a name under every if: and unless: of a document, however deep.
    def terms(value)
      case value
      when Hash
        value.values_at("if", "unless").compact.flatten.select { it.key?("name") } + value.values.flat_map { terms(it) }
      when Array then value.flat_map { terms(it) }
      else []
      end
    end

    # The statements whose position no record of the document has.
    def lost(book)
      found = positions(read(book))
      book.said.reject { found.include?({ "file" => it.below, "line" => it.line, "last_line" => it.last_line }) }
          .map(&:to_s)
    end

    def positions(value)
      case value
      when Hash  then [*([value["at"]] if value["at"]), *value.values.flat_map { positions(it) }]
      when Array then value.flat_map { positions(it) }
      else []
      end
    end

    # The document is made while the files are there: a formula is quoted from its file.
    def shop(more) = in_a_directory("main.rb" => SHOP + more) { read(Vademecum.load(it)) }
    def load(more) = in_a_directory("main.rb" => SHOP + more) { Vademecum.load(it) }

    def in_a_directory(files)
      Dir.mktmpdir("vademecum-data") do |dir|
        files.each { |name, text| File.write(File.join(dir, name), text) }
        yield dir
      end
    end

    # Every record of a document, as the keys that lead to it and its own keys. Conditions, free values and the inputs of
    # an example have forms of their own.
    def records(value, path = [])
      case value
      when Hash
        inner = value.except("if", "unless", "inputs", "gives", "default", "amount", "because")
        [[["document", *path], value.keys], *inner.flat_map { |key, held| records(held, [*path, key]) }]
      when Array then value.flat_map { records(it, path) }
      else []
      end
    end

    # What the guide says a record holds: all its keys, and those that are always there (a word may take no name or no
    # sentence, and the guide says so once for all).
    Told = Data.define(:all, :always)
    def told(keys)      = Told.new(all: keys, always: keys)
    def statement(keys) = Told.new(all: keys + table(COMMON).keys, always: keys + table(COMMON).keys - %w[name text])
    COMMON = "What the record of a statement always holds"
    BEING  = "What an actor, a place and a thing say of themselves"
    WAITS  = "Status: what waits"

    # The keys of the record under a key, given the key of the record around it.
    def in_the_guide(around, key = nil)
      case [around, key]
      in ["document", nil]                                         then told(table("The document").keys)
      in ["document", "product" | "areas" | "externals"]           then statement([])
      in ["document", "actors"]                                    then statement(own("Actors") + own(BEING))
      in ["document", "entities"]
        statement(own("Entities: places and things") + own(BEING))
      in ["document", "actions"]
        statement(own("Actions and events") + own("An action"))
      in ["document", "events"]                                    then statement(own("Actions and events"))
      in ["document", "scenarios"]
        statement(own("Scenarios and journeys", "scenario"))
      in ["document", "journeys"]
        statement(own("Scenarios and journeys", "journey"))
      in ["document", "rules" | "limits" | "settings"]             then statement(own(RULES, key.chomp("s")))
      in ["status", "assumed" | "questions"]
        statement(own(RULES, "question") + %w[in_progress drafts])
      in ["status", "in_progress"]                                 then told(row(WAITS, key))
      in ["status", "drafts"]                                      then told(row(WAITS, "in_progress"))
      in [_, "questions"]                                          then statement(own(RULES, "question"))
      in [_, "formulas"]                                           then statement([])
      in [_, "examples"]                                           then statement(own(RULES, "example"))
      in ["limits", "per"]                                         then told(row(RULES, key))
      in [_, "roles"]                                              then statement(own("Actors", "role"))
      in [_, "accessed_by"]
        statement(own("Entities: places and things", key))
      in [_, "kinds"]                                              then told(row("Entities: places and things", key))
      in [_, "links" | "moves" | "allow" | "effects" | "steps"]       then statement(own(key))
      in [_, "never"]                                              then statement(row("An action", key))
      in [_, "starts_as"]                                          then statement(row(BEING, key))
      in [_, "features"]                                           then statement(own(BEING, "feature"))
      in [_, "flags"]                                              then statement([])
      in [_, "states" | "values" | "created_as" | "holds" | "linked"] then told(row(BEING, key))
      in [_, "touching"]                                           then told(row(BEING, key).first(5))
      in ["touching", _]                                           then told(row(BEING, "touching").drop(5))
      in ["moves", "moved_by"]                                     then told(row("moves", key))
      in [_, "along"]                                              then told(row("Scenarios and journeys", key))
      in ["document", "status"]                                    then told(table(WAITS).keys)
      in ["document", "gaps"]                                      then told(%w[kind label found])
      in [_, "found"]                                              then told(row("Gaps", key))
      in ["document", "covered"]                                   then told(%w[looked read alone away not_read scenarios
                                                                               actions strangers nameless])
      in ["covered", "strangers"]                                  then told(%w[scenarios cases])
      in ["strangers", _]                                          then told(strangers_in_the_guide.fetch(key))
      in [_, "at"]
        told(JSON.parse(guide[/^`at` is `(.*?)`/, 1]).keys)
      in ["covered" | "scenarios" | "actions" | "cases" | "strangers", _] then told(row(COVERED, key))
      else nil
      end
    end
    RULES   = "Rules, limits, settings and questions"
    COVERED = "Covered: what the test files name"

    def strangers_in_the_guide
      table(COVERED)["strangers"].scan(/`(\w+)` \((.*?)\)/).to_h { |key, keys| [key, keys.scan(/\w+/)] }
    end

    # The keys of a table that stand in its record itself, or in the record of a kind: a row that starts with "In a …:"
    # is of that kind alone, one that starts with none is of every kind the table is for.
    def own(table, kind = nil)
      rows = table(table).transform_values { it[/\AIn (.*?):/, 1] }
      both = kind.nil? || %w[scenario journey].include?(kind)
      rows.select { |_, of| of ? kind && of.match?(/\A(?:an? )?(?:line of `)?#{kind}\b/) : both }.keys
    end

    # The keys that the row of a key names: a record too small for a table of its own.
    def row(table, key) = table(table).fetch(key)[/\A.*?\.(?= In a )|\A.*/].scan(/`(\w+)`/).flatten - [key, "null"]

    # The tables of the guide whose rows end with where a value comes from, by the record that the line above names or
    # else by the heading they stand under: each key with its meaning.
    def table(name) = tables.fetch(name)
    def tables
      @tables ||= guide.split(/^\#{2,3} /).drop(1).flat_map do |section|
        heading, *text = section.lines(chomp: true)
        parts = text.chunk_while { |line, below| line.start_with?("|") == below.start_with?("|") }
        parts.each_slice(2).filter_map do |above, rows|
          next unless rows&.first&.end_with?("| From |")

          named = above.join("\n").strip.split("\n\n").last.to_s
          label = named[/\AA record of `(\w+)`/, 1] || named[/\A(An action) also holds/, 1] || heading
          [label, rows.drop(2).flat_map { cells(it) }.to_h]
        end
      end.to_h
    end
    def cells(row)
      keys, meaning, = row.delete_prefix("| ").split(" | ")
      keys.scan(/`(\w+)`/).flatten.map { [it, meaning] }
    end
    def guide = @guide ||= File.read(File.join(ROOT, "docs", "data.md"), encoding: Encoding::UTF_8)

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
