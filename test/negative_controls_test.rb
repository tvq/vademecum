# frozen_string_literal: true

# Deliberate mistakes: each control copies a spec, makes one change and expects loading to stop with one line that
# names the file and the line of the change, says what is wrong and, where a name is near, which one was meant.
# Run: ruby test/negative_controls_test.rb   (TMPDIR decides where the copies go)

require "minitest/autorun"
require "fileutils"
require "tmpdir"
require_relative "../lib/vademecum"

class NegativeControlsTest < Minitest::Test
  ROOT  = File.expand_path("..", __dir__)
  SPECS = { campfire: "examples/campfire", accounting: "examples/accounting" }.freeze   # the controls are cut to these

  # [what, spec, file, text, replacement, fragments of the message, line of the error when not the changed one]
  CONTROLS = [
    # product, area, actor, role, external
    ["product a second time", :campfire, "main.rb", "actor :guest,", "product :chat, \"a chat\"\nactor :guest,",
     ["product stands once in the whole spec (main.rb:1)"]],
    ["area not as the first statement", :campfire, "conversation.rb", "define :message,",
     "area :talk, \"rozmowa\"\ndefine :message,", ["area stands once, as the first statement of the file"]],
    ["actor a second time", :campfire, "main.rb", "actor :guest,    \"a person who is not signed in\"",
     "actor :guest,    \"a person who is not signed in\"\nactor :guest, \"a guest\"",
     [":guest was already introduced at main.rb:10"], 11],
    ["role is: not at a role", :campfire, "main.rb", "is: :member", "is: :membr",
     [":membr is not another role of the actor :user", "Did you mean :member?"]],
    ["role at the top level", :campfire, "main.rb", "external :mail_server,", "role :mail_server,",
     ["role does not stand at the top level", "these do: product, area"]],
    ["external without a sentence", :campfire, "main.rb",
     "external :web_page,     \"any page on the internet that someone pasted a link to in a message\"",
     "external :web_page, \"\"", ["external: the name is a symbol", "string that is not empty"]],
    # place, accessed_by, through:, define, in:, of:
    ["place without accessed_by", :campfire, "rooms.rb", "  accessed_by :member, :bot, through: :membership\n", "",
     ["place :room needs one accessed_by line"], 3],
    ["accessed_by: an unknown role", :campfire, "rooms.rb", "accessed_by :member, :bot,", "accessed_by :member, :bots,",
     [":bots is not an actor or a role", "Did you mean :bot?"]],
    ["through: a thing from outside the place", :campfire, "rooms.rb", "through: :membership", "through: :session",
     [":session must stand in: :room and be somebody's (of:)"]],
    ["through: a list", :campfire, "rooms.rb", "through: :membership", "through: [:membership, :session]",
     ["through: takes one name, not a list"]],
    ["define without a symbol for a name", :campfire, "conversation.rb", "define :sound,", "define \"sound\",",
     ["define: the name is a symbol (:name)"]],
    ["in: with a typo", :accounting, "accounting.rb", "one sells to\", in: :company", "one sells to\", in: :compny",
     [":compny is not a place or a thing", "Did you mean :company?"]],
    ["of: not at an actor", :campfire, "rooms.rb", "of: :user do", "of: :room do", [":room is not an actor"]],
    ["of: with a typo in a list", :accounting, "accounting.rb", "of: [:owner, :accountant]", "of: [:owner, :acountant]",
     [":acountant is not an actor", "Did you mean :accountant?"], 14],
    # one, many, is:, optional:
    ["one: an unknown entity", :campfire, "setup.rb", "one  :join_code", "one  :join_cod",
     [":join_cod is not a place, a thing or an actor", "Did you mean :join_code?"]],
    ["one: is: without a sentence", :campfire, "setup.rb", "one  :join_code", "one  :join_code, is: :account",
     ["is: goes with a name and its sentence"]],
    ["one: is: with a typo", :accounting, "accounting.rb", "is: :customer", "is: :custmer",
     [":custmer is not a place, a thing or an actor", "Did you mean :customer?"]],
    ["one: is: a list", :accounting, "accounting.rb", "is: :customer", "is: [:customer, :invoice]",
     ["is: takes one name, not a list"]],
    ["many with optional:", :campfire, "setup.rb", "many :settings, \"settings\"",
     "many :settings, \"settings\", optional: true",
     ["many does not take optional:.", "It takes: is:, because:, about:"]],
    ["many: is: with a typo", :accounting, "accounting.rb", "is: :invoice", "is: :invoce",
     [":invoce is not a place, a thing or an actor", "Did you mean :invoice?"]],
    ["optional: other than true", :campfire, "setup.rb", "\"logo\", optional: true", "\"logo\", optional: :maybe",
     ["optional: takes only true"]],
    ["one: a string for a name", :campfire, "main.rb", "one    :name,          \"name\"", "one    \"name\"",
     ["one: the name is a symbol (:name)", "string that is not empty"]],
    # kinds, states, starts_as, flag, local names
    ["kinds a second time", :campfire, "rooms.rb", "end\nrule :outsiders", "  kinds :big, :small\nend\nrule :outsiders",
     ["kinds stands once in an entity"]],
    ["kinds with one value", :campfire, "setup.rb", "  states :pending,", "  kinds :only\n  states :pending,",
     ["kinds lists at least two values"]],
    ["states of the life a second time", :campfire, "setup.rb", "  states :pending, :processing, :completed, :failed\n",
     "  states :pending, :processing, :completed, :failed\n  states :new, :old\n",
     ["states (the life of the entity) stands once in an entity"], 55],
    ["a feature without values", :accounting, "accounting.rb", "  one    :buyer,",
     "  states :rating, \"a rating\"\n  one    :buyer,",
     ["states lists at least two values", "a feature starts with its name and sentence"]],
    ["a name in an entity like a global name", :campfire, "main.rb", "one    :avatar,", "one    :room,  ",
     [":room is already a name in the spec; in :user pick another"]],
    ["a name in an entity twice", :campfire, "main.rb", "one    :description,", "one    :name,       ",
     [":name was already introduced in :user (main.rb:12)"]],
    ["starts_as: an unknown value", :campfire, "rooms.rb", "starts_as :everything", "starts_as :everythin",
     [":everythin is not a state or a value of a feature in :membership", "Did you mean :everything?"]],
    ["starts_as if: an unknown kind of another thing", :campfire, "rooms.rb",
     "starts_as :everything, if: { room: :direct }", "starts_as :everything, if: { room: :drect }",
     [":drect is not a kind", "in :room", "Did you mean :direct?"]],
    ["flag without a sentence", :campfire, "rooms.rb", "flag :present, \"the user is present in the room when they have " \
     "it open on any device\"", "flag :present", ["a name, a sentence or a number is missing"]],
    ["flag: a string for a name", :campfire, "rooms.rb", "  flag :present,",
     "  flag \"busy\", \"taken\"\n  flag :present,", ["flag: the name is a symbol (:name)"]],
    ["a name like a condition word", :campfire, "main.rb", "external :mail_server,",
     "actor :own, \"an owner\"\nexternal :mail_server,", [":own is a condition word (if: :own); pick another name"]],
    # action, CRUD, from:, to:, by:, allow, never, if:, unless:, :creator, :own, also_outside:
    ["action with two operations", :campfire, "identity.rb", "reads:   :user, by: :member",
     "reads:   :user, changes: :user, by: :member",
     ["action :view_profile says what it does to a thing with exactly one of"]],
    ["action without by: and without allow", :campfire, "search.rb", "deletes: :query, by: :member", "deletes: :query",
     ["action :clear_recent_queries does not say who may: no by: in the header, no allow in the block"]],
    ["by: in the header and allow in the block", :campfire, "conversation.rb", "creates: :custom_emoji do",
     "creates: :custom_emoji, by: :administrator do",
     ["action :add_emoji has by: in the header and allow in the block"]],
    ["creates: an unknown thing", :accounting, "accounting.rb", "creates: :company, by: :owner do",
     "creates: :compny, by: :owner do", [":compny is not a place, a thing or an actor", "Did you mean :company?"]],
    ["reads: with to:", :campfire, "setup.rb", "reads: :import, by: :administrator do",
     "reads: :import, to: :completed, by: :administrator do", ["from: and to: go only with changes:"]],
    ["deletes: an unknown thing in an effect", :campfire, "rooms.rb", "deletes: :message\nend", "deletes: :mesage\nend",
     [":mesage is not a place, a thing or an actor", "Did you mean :message?"]],
    ["on: with a typo", :accounting, "accounting.rb", "on:      :invoice, by: :owner",
     "on:      :invoic, by: :owner", [":invoic is not a place, a thing or an actor", "Did you mean :invoice?"]],
    ["from: an unknown state", :accounting, "accounting.rb", "from: :draft,", "from: :drafted,",
     [":drafted is not a state in :invoice", "Did you mean :draft?"]],
    ["to: an unknown state", :campfire, "identity.rb", "to: :banned, by:", "to: :baned, by:",
     [":baned is not a state in :user", "Did you mean :banned?"]],
    ["to: a value of a feature in the header", :campfire, "rooms.rb", "changes: :membership,\n",
     "changes: :membership, to: :everything,\n",
     [":everything is a value of a feature of :membership, not a state of its life",
      "Write it in the block: effect \"…\", changes: :membership, to: :everything"]],
    ["if: in the header with allow in the block", :campfire, "rooms.rb", "creates: :room do", "creates: :room, if: :direct do",
     ["if:, unless: and also_outside: in the header go together with by:",
      "write the condition on each allow line"]],
    ["by: an unknown role in the header", :campfire, "setup.rb", "name or logo\", changes: :account, by: :administrator",
     "name or logo\", changes: :account, by: :adminstrator", [":adminstrator is not an actor or a role",
                                                           "Did you mean :administrator?"]],
    ["allow: an unknown role", :campfire, "rooms.rb", "allow  :member, unless: :rooms_by_admins_only",
     "allow  :membr, unless: :rooms_by_admins_only", [":membr is not an actor or a role", "Did you mean :member?"]],
    ["never without a condition", :campfire, "conversation.rb",
     "never  if: \"it is a voice note\", unless: :voice_notes", "never  about: :voice_notes",
     ["never needs if: or unless:"]],
    ["if: an unknown kind", :campfire, "rooms.rb", "never  if: :direct,", "never  if: :drect,",
     [":drect is not a state, a kind, a flag or a role in :room, nor a setting", "Did you mean :direct?"]],
    ["unless: an unknown setting", :campfire, "conversation.rb", "unless: :voice_notes", "unless: :voice_note",
     ["nor a setting, nor the word :creator or :own", "Did you mean :voice_notes?"]],
    ["if: with an unknown other thing", :campfire, "identity.rb", "by: :guest, if: { user: :active } do",
     "by: :guest, if: { usr: :active } do", [":usr is not a place, a thing or an actor", "Did you mean :user?"]],
    [":creator at a thing nobody creates", :campfire, "rooms.rb", "by: :member, if: :own do",
     "by: :member, if: :creator do", [":creator means nothing for :membership: no action with creates: creates it"],
     55],
    [":own at a thing that is nobody's", :campfire, "conversation.rb", "by: [:member, :bot], if: :creator",
     "by: [:member, :bot], if: :own",
     [":own means nothing for :boost: it is not somebody's (of:) and is not an actor"]],
    ["also_outside: outside a place", :campfire, "notifications.rb", "on: :push_subscription, by: :member, if: :own do",
     "on: :push_subscription, by: :member, if: :own, also_outside: true do",
     ["also_outside: means nothing: :push_subscription does not live in any place"]],
    ["also_outside: other than true", :campfire, "conversation.rb", "by: [:member, :bot], if: :creator",
     "by: [:member, :bot], if: :creator, also_outside: :yes", ["also_outside: takes only true"]],
    ["the thing of an action as a list", :accounting, "accounting.rb", "on:      :invoice, by: :owner",
     "on: [:invoice, :customer], by: :owner", ["on: takes one name, not a list; write one action for each thing"]],
    # effect, sets:, clears:, only:, via:, event
    ["effect without a sentence", :campfire, "conversation.rb",
     "effect \"disappears at once for everyone who has the room open\"", "effect deletes: :boost",
     ["effect needs a sentence"]],
    ["effect for an action from the same file", :campfire, "conversation.rb", "limit :boost_length,",
     "effect :post, \"changes the counter\"\nlimit :boost_length,",
     ["write an effect of an action or event from the same file in its block (:post, conversation.rb:7)"]],
    ["effect for an unknown action", :campfire, "notifications.rb", "effect :sign_out,", "effect :sign_ot,",
     [":sign_ot is not an action or an event", "Did you mean :sign_out?"]],
    ["effect outside a block without an action", :campfire, "notifications.rb", "effect :sign_out,", "effect",
     ["effect outside a block starts with the name of one action or event"]],
    ["effect outside a block for a list of actions", :campfire, "notifications.rb", "effect :sign_out,",
     "effect [:sign_out, :ban],", ["effect outside a block starts with the name of one action or event"]],
    ["sets: an unknown flag", :campfire, "notifications.rb", "sets: :unread", "sets: :unred",
     [":unred is not a flag in :membership", "Did you mean :unread?"], 19],
    ["clears: without changes:", :campfire, "notifications.rb", "changes: :membership, clears: :unread",
     "clears: :unread", ["to:, sets: and clears: go with an effect that has changes:"]],
    ["only: an unknown value", :campfire, "rooms.rb", "only: [:everything, :nothing]", "only: [:everything, :nothng]",
     [":nothng is not a kind, a state or a value of a feature in :membership", "Did you mean :nothing?"]],
    ["via: not at an outside service", :campfire, "conversation.rb", "via: :web_page", "via: :web_pag",
     [":web_pag is not an outside service (external)", "Did you mean :web_page?"]],
    ["via: a list in an effect", :campfire, "conversation.rb", "via: :web_page", "via: [:web_page, :mail_server]",
     ["via: takes one name, not a list; write one effect for each outside service"]],
    ["via: a list in a header", :accounting, "accounting.rb", "via: :bank", "via: [:bank, :card_network]",
     ["via: takes one name, not a list"]],
    ["the thing of an effect as a list", :campfire, "rooms.rb", "deletes: :message", "deletes: [:message, :boost]",
     ["deletes: takes one name, not a list; write one effect for each thing"]],
    ["event with by:", :campfire, "setup.rb", "\"no other import is running\", changes: :import,",
     "\"no other import is running\", by: :operator, changes: :import,", ["event does not take by:."]],
    ["event without an operation", :campfire, "bots.rb", "an empty response\", on: :webhook do",
     "an empty response\" do", ["event :webhook_stays_silent says what it does to a thing with exactly one of"]],
    # scenario, step, journey
    ["scenario without steps", :campfire, "search.rb",
     "  step :member, :search_messages, \"types the words\"\n  step :member, :enter, \"goes from a result to the conversation " \
     "around that message\"\n", "", ["scenario :find_message has no steps"], 14],
    ["scenario: an unknown hero", :campfire, "conversation.rb", "scenario :post_message, :member,",
     "scenario :post_message, :membre,", [":membre is not an actor or a role", "Did you mean :member?"]],
    ["step: somebody who may not do it", :campfire, "conversation.rb", "step :member, :add_boost",
     "step :guest, :add_boost", [":guest may not :add_boost; these may: :member, :bot"]],
    ["step: an unknown action", :campfire, "conversation.rb", "step :member, :post\n", "step :member, :pots\n",
     [":pots is not an action", "Did you mean :post?"]],
    ["step if: an unknown kind", :campfire, "rooms.rb", "\"enters the room's name\", if: :open",
     "\"enters the room's name\", if: :opne", [":opne is not a kind", "in :room", "Did you mean :open?"]],
    ["step without an action and a sentence", :campfire, "setup.rb",
     "step :operator, \"starts the installation on a server\"", "step :operator",
     ["a step needs an action or a sentence"]],
    ["step: a list of actors", :campfire, "setup.rb", "step :operator, \"starts the installation on a server\"",
     "step [:operator, :administrator], \"starts the installation on a server\"",
     ["a step names one actor or role and one action, not a list; write one step for each"]],
    ["step: a list of actions", :accounting, "accounting.rb", "step :owner,      :mark_paid,",
     "step :owner, [:mark_paid, :issue],",
     ["a step names one actor or role and one action, not a list; write one step for each"]],
    ["journey through: with a typo", :campfire, "scenarios.rb", ":find_message]", ":find_mesage]",
     [":find_mesage is not a scenario", "Did you mean :find_message?"], 8],
    # rule, about:, source:, because:, formula, example
    ["rule about: an unknown name", :campfire, "setup.rb", "about: :outgoing_mail\n", "about: :outgoing_male\n",
     [":outgoing_male is not a name in the spec", "Did you mean :outgoing_mail?"]],
    ["never about: an unknown name", :campfire, "conversation.rb", "about: :attachment_size_cap",
     "about: :attachment_size_cp", [":attachment_size_cp is not a name", "Did you mean :attachment_size_cap?"]],
    ["source: at a limit", :campfire, "search.rb", "10, :queries, about: :query",
     "10, :queries, source: \"the code\", about: :query", ["limit does not take source:."]],
    ["because: not a sentence", :campfire, "identity.rb",
     "because: \"people should know whom to ask for help with their account\"", "because: :help",
     ["because: takes a quoted sentence that is not empty"], 87],
    ["if: an empty sentence", :campfire, "rooms.rb", "if: \"they come in from a link to a specific message\"", "if: \"\"",
     ["a condition is a name or a sentence that is not empty"]],
    ["in: at itself", :campfire, "conversation.rb", "or an emoji\", in: :message", "or an emoji\", in: :boost",
     [":boost does not live in itself (in:)"]],
    ["formula outside a rule", :accounting, "accounting.rb", "question \"May", "formula ->(a:) { a }\nquestion \"May",
     ["formula does not stand at the top level"]],
    ["example that disagrees with the formula", :accounting, "accounting.rb", "gives: 23r", "gives: 24r",
     ["the formula of :vat gives 23r, but the example says 24r"]],
    ["example with a decimal fraction", :accounting, "accounting.rb", "net: 100r,", "net: 100.0,",
     ["net: decimal fraction; write exact numbers, for example 0.23r"]],
    ["example with inputs the formula does not take", :accounting, "accounting.rb", "example net: 0.99r,",
     "example amount: 0.99r,", ["the formula of :vat does not take these inputs"]],
    ["formula that is not a formula", :accounting, "accounting.rb", "formula ->(net:, rate:) { (net * rate).round(2) }",
     "formula \"net * rate\"", ["formula takes a formula written as code"]],
    ["example the formula cannot calculate", :accounting, "accounting.rb", "example net: 0.99r, rate: 0.23r,",
     "example net: 0.99r, rate: \"0.23\",", ["the formula of :vat could not calculate this example (TypeError"]],
    ["about: a string", :campfire, "setup.rb", "about: :outgoing_mail\n", "about: \"outgoing_mail\"\n",
     ["about: \"outgoing_mail\" is not a name; a symbol goes here"]],
    ["role is: a string", :campfire, "main.rb", "is: :member", "is: \"member\"",
     ["is: \"member\" is not a name; a symbol goes here"]],
    # limit, per:, setting, default:, question
    ["limit: an unknown unit", :campfire, "conversation.rb", "16, :characters,", "16, :charactes,",
     [":charactes is not a unit", "Did you mean :characters?"]],
    ["limit: a number as a string", :campfire, "notifications.rb", "200, :characters", "\"200\", :characters",
     ["limit needs a number, not \"200\""]],
    ["limit per: an unknown unit of time", :campfire, "identity.rb", "per: [15, :minutes]", "per: [15, :minute]",
     ["per: takes [number, unit of time], not [15, :minute]", "Did you mean :minutes?"]],
    ["setting by: an unknown actor", :campfire, "setup.rb", "by: :operator, default: false",
     "by: :operatr, default: false", [":operatr is not an actor or a role", "Did you mean :operator?"], 3],
    ["setting with a typo in default:", :campfire, "setup.rb", "default: true", "defalt: true",
     ["setting does not take defalt:. Did you mean default:?"]],
    ["question about: an unknown name", :campfire, "bots.rb", "Is that intended?\", about: :bot",
     "Is that intended?\", about: :bto", [":bto is not a name in the spec", "Did you mean :bot"]],
    ["question without a question", :campfire, "bots.rb",
     "question \"A bot belongs to all open rooms, so it can read every one of them. Is that intended?\"",
     "question \"\"", ["question takes a question in quotes"]],
    # the language itself
    ["a block after a word that does not open one", :campfire, "bots.rb", "Is that intended?\", about: :bot",
     "Is that intended?\", about: :bot do\n  define :lost, \"lost\"\nend", ["question does not open a block (do … end)"]],
    ["Ruby that is not a statement", :campfire, "conversation.rb", "rule :typing_is_visible",
     "raise \"stop\"\nrule :typing_is_visible", ["cannot be read as a statement of a spec (RuntimeError: stop)"]],
    ["a file that ends the program", :campfire, "conversation.rb", "rule :typing_is_visible",
     "exit\nrule :typing_is_visible", ["cannot be read as a statement of a spec (SystemExit"]],
    ["a word with a typo", :campfire, "conversation.rb", "rule :typing_is_visible", "rul :typing_is_visible",
     ["there is no word rul. Did you mean rule?"]],
    ["an unknown option", :campfire, "rooms.rb", "reads: :room, by: :member do", "reads: :room, who: :member do",
     ["action does not take who:.", "It takes: creates:"]]
  ].freeze

  def test_the_product_opens_main
    Dir.mktmpdir("vademecum-main") do |dir|
      File.write(File.join(dir, "main.rb"), %(actor :writer, "somebody who writes"\n))
      File.write(File.join(dir, "notes.rb"), %(product :notes, "a team's notes"\n))
      error = assert_raises(Vademecum::Error) { Vademecum.load(dir) }
      assert_equal "notes.rb:1: product stands in the file main.rb: that file describes the product roughly",
                   error.message

      File.write(File.join(dir, "main.rb"), %(actor :writer, "somebody who writes"\nproduct :notes, "a team's notes"\n))
      File.write(File.join(dir, "notes.rb"), %(actor :reader, "somebody who reads"\n))
      error = assert_raises(Vademecum::Error) { Vademecum.load(dir) }
      assert_equal "main.rb:2: product is the first statement of the file", error.message
    end
  end

  def test_each_mistake_stops_at_its_line_with_a_hint
    assert_operator CONTROLS.size, :>=, 35
    failures = CONTROLS.filter_map { |control| verdict(*control) }
    assert_empty failures, "\n#{failures.join("\n")}"
  end

  def test_one_control_for_every_word_and_every_option
    said = CONTROLS.map { |control| control.values_at(0, 4, 5).flatten.join(" ") }.join(" ")
    missing = (Vademecum::WORDS + Vademecum::OPTIONS.values.flatten.uniq + %i[because about]).reject do |word|
      said.match?(/\b#{word}\b/)
    end
    assert_empty missing, "words and options without a control: #{missing.join(", ")}"
  end

  def test_the_untouched_specs_load
    %i[campfire accounting].each { assert_kind_of Vademecum::Book, Vademecum.load(File.join(ROOT, SPECS.fetch(it))) }
  end

  # Plain methods only, and what the spec says cannot change after loading (a formula is code, so it is not frozen).
  def test_no_magic_and_nothing_mutable
    code = Dir[File.join(ROOT, "{lib,bin}", "**", "*")].select { File.file?(it) }.flat_map { File.readlines(it) }
    assert_empty code.grep_v(/\A\s*#/).grep(/method_missing|define_method|\beval\b|instance_eval|class_eval|send\(/)
    said = Vademecum.load(File.join(ROOT, SPECS.fetch(:campfire))).said
    assert said.all? { Ractor.shareable?(it) }
    assert_raises(FrozenError) { said.first.opts[:about] = :x }
  end

  private
    def verdict(what, spec, file, text, replacement, fragments, line = nil)
      Dir.mktmpdir("vademecum-control") do |dir|
        FileUtils.cp_r(File.join(ROOT, SPECS.fetch(spec), "."), dir)
        path = File.join(dir, file)
        source = File.read(path)
        return "#{what}: the text occurs #{source.scan(text).size} times in #{file}" unless source.scan(text).size == 1

        line ||= source[0...source.index(text)].count("\n") + 1
        File.write(path, source.sub(text) { replacement })
        Vademecum.load(dir)
        "#{what}: the spec loaded"
      rescue Vademecum::Error => error
        message = error.message
        missing = ["#{file}:#{line}: ", *fragments].reject { message.include?(it) }
        if missing.any? then "#{what}: no #{missing.inspect} in:\n    #{message}"
        elsif message.lines.size != 1 then "#{what}: more than one line:\n    #{message}"
        end
      end
    end
end
