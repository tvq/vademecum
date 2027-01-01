# frozen_string_literal: true

# Deliberate mistakes: each control copies a spec, makes one change and expects loading to stop with one line that
# names the file and the line of the change, says what is wrong and, where a name is near, which one was meant.
# Run: ruby test/negative_controls_test.rb   (TMPDIR decides where the copies go)

require "minitest/autorun"
require "fileutils"
require "json"
require "tmpdir"
require_relative "../lib/vademecum"

class NegativeControlsTest < Minitest::Test
  ROOT  = File.expand_path("..", __dir__)
  SPECS = { campfire: "examples/campfire", accounting: "examples/accounting" }.freeze   # the controls are cut to these
  EVERY = "Every .rb file under the directory given must be a spec file: remove this line, or give the directory " \
          "of the spec (usually vademecum/)"   # how the message about a line that is not a statement ends
  NO_SPEC = "this is not a spec file: none of its statements starts with a word of the vocabulary, and no file was " \
            "run. Every .rb file under the directory given must be a spec file: take this file out, or give the " \
            "directory of the spec (usually vademecum/)"   # the message about a whole file, after its name and line

  # A small spec for what the examples do not say; the tests add statements to it.
  SHOP = <<~'SPEC'
    product :shop, "a shop"
    external :bank, "a bank"
    actor :clerk, "somebody who sells"
    place :till, "where the money is" do
      accessed_by :clerk
    end
    define :sale, "what somebody bought", in: :till, of: :clerk do
      states :open, :closed
    end
    action :sell, "to sell", creates: :sale, by: :clerk
  SPEC

  # Every option whose value is no free one, and every word that takes names by position: a statement with a value to
  # put in, and the line of it that says the value.
  PLACES = {
    "in"          => ['define :x, "x", in: %s', 1], "of" => ['define :x, "x", of: %s', 1],
    "accessed_by" => ["place :x, \"x\" do\n  accessed_by :clerk, (%s)\nend", 2],
    "through"     => ["place :x, \"x\" do\n  accessed_by :clerk, through: %s\nend", 2],
    "is"          => ["actor :x, \"x\" do\n  role :y, \"y\", is: %s\nend", 2],
    "optional"    => ["define :x, \"x\" do\n  one :y, \"y\", optional: %s\nend", 2],
    "kinds"       => ["define :x, \"x\" do\n  kinds :a, (%s)\nend", 2],
    "b"           => ["define :x, \"x\" do\n  states :a, b: %s\nend", 2],
    "starts_as"   => ["define :x, \"x\" do\n  states :a, :b\n  starts_as(%s)\nend", 3],
    "changes"     => ['action :x, "x", changes: %s, by: :clerk', 1], "on" => ['action :x, "x", on: %s, by: :clerk', 1],
    "creates"     => ['action :x, "x", creates: %s, by: :clerk', 1],
    "from"        => ['action :x, "x", changes: :sale, from: %s, by: :clerk', 1],
    "to"          => ['action :x, "x", changes: :sale, to: %s, by: :clerk', 1],
    "by"          => ['action :x, "x", on: :sale, by: %s', 1], "via" => ['action :x, "x", on: :sale, by: :clerk, via: %s', 1],
    "if"          => ['action :x, "x", on: :sale, by: :clerk, if: %s', 1],
    "unless"      => ['action :x, "x", on: :sale, by: :clerk, unless: %s', 1],
    "also_outside" => ['action :x, "x", on: :sale, by: :clerk, also_outside: %s', 1],
    "allow"       => ["action :x, \"x\", on: :sale do\n  allow :clerk, (%s)\nend", 2],
    "effect"      => ["action :x, \"x\", on: :sale, by: :clerk do\n  effect \"y\", (%s)\nend", 2],
    "sets"        => ["action :x, \"x\", on: :sale, by: :clerk do\n  effect \"y\", changes: :sale, sets: %s\nend", 2],
    "clears"      => ["action :x, \"x\", on: :sale, by: :clerk do\n  effect \"y\", changes: :sale, clears: %s\nend", 2],
    "only"        => ["action :x, \"x\", on: :sale, by: :clerk do\n  effect \"y\", only: %s\nend", 2],
    "step"        => ["scenario :x, :clerk, \"x\" do\n  step :clerk, :sell, (%s)\nend", 2],
    "status"      => ["scenario :x, :clerk, \"x\", status: %s do\n  step :clerk, :sell\nend", 1],
    "journey"     => ['journey :x, (%s), "x", through: [:y]', 1],
    "define"      => ['define((%s), "x")', 1], "about" => ['rule :x, "x", about: %s', 1],
    "because"     => ['rule :x, "x", because: %s', 1], "formula" => ["rule :x, \"x\" do\n  formula(%s)\nend", 2],
    "limit"       => ['limit :x, "x", (%s), :days', 1], "per" => ['limit :x, "x", 1, :attempts, per: %s', 1],
    "question"    => ["question(%s)", 1], "assumed" => ['question "x?", assumed: %s', 1]
  }.freeze

  # [what, spec, file, text, replacement, fragments of the message, line of the error when not the changed one]
  CONTROLS = [
    # product, area, actor, role, external
    ["product a second time", :campfire, "main.rb", "actor :guest,", "product :chat, \"a chat\"\nactor :guest,",
     ["product stands once in the whole spec (main.rb:1)"]],
    ["area not as the first statement", :campfire, "conversation.rb", "define :message,",
     "area :talk, \"a talk\"\ndefine :message,", ["area stands once, as the first statement of the file"]],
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
    ["through: false", :campfire, "rooms.rb", "through: :membership", "through: false",
     ["false is not a name; a symbol goes here"]],
    ["one with nil for its sentence", :campfire, "setup.rb", "one  :join_code", "one  :join_code, nil",
     ["one: the name is a symbol (:name)", "string that is not empty"]],
    ["through: a list", :campfire, "rooms.rb", "through: :membership", "through: [:membership, :session]",
     ["through: takes one name, not a list"]],
    ["define without a symbol for a name", :campfire, "conversation.rb", "define :sound,", "define \"sound\",",
     ["define: the name is a symbol (:name)"]],
    ["in: with a typo", :accounting, "accounting.rb", "one sells to\", in: :company", "one sells to\", in: :compny",
     [":compny is not a place or a thing", "Did you mean :company?"]],
    ["in: a list", :accounting, "accounting.rb", "one sells to\", in: :company",
     "one sells to\", in: [:company, :invoice]",
     ["in: takes one name, not a list; a thing lives in exactly one place or thing"]],
    ["in: a list of one", :campfire, "conversation.rb", "an emoji\", in: :message", "an emoji\", in: [:message]",
     ["in: takes one name, not a list"]],
    ["in: an empty list", :campfire, "conversation.rb", "an emoji\", in: :message", "an emoji\", in: []",
     ["in: [] says nothing; write what in: takes, or leave it out"]],
    ["if: an empty list", :accounting, "accounting.rb", "by: :accountant, if: :issued", "by: :accountant, if: []",
     ["if: [] is no condition. if: takes a name, { thing: :name }, a sentence, or a list of those"]],
    ["of: an empty list", :accounting, "accounting.rb", "of: [:owner, :accountant]", "of: []",
     ["of: [] says nothing; write what of: takes, or leave it out"], 14],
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
    ["kinds with one value and because:", :campfire, "setup.rb", "  states :pending,",
     "  kinds :only, because: \"it is so\"\n  states :pending,", ["kinds lists at least two values"]],
    ["states with one value and about:", :campfire, "search.rb", "define :query, ",
     "define :hunt, \"a hunt\" do\n  states :only, about: :query\nend\ndefine :query, ",
     ["states lists at least two values"], 4],
    ["states because: not a sentence", :campfire, "setup.rb", ":completed, :failed\n",
     ":completed, :failed, because: :help\n", ["because: takes a quoted sentence that is not empty"]],
    ["states about: an unknown name", :campfire, "setup.rb", ":completed, :failed\n",
     ":completed, :failed, about: :acount\n", [":acount is not a name in the spec", "Did you mean :account?"]],
    ["kinds about: a string", :accounting, "accounting.rb", "  one    :buyer,",
     "  kinds :domestic, :foreign, about: \"customer\"\n  one    :buyer,",
     ["about: \"customer\" is not a name; a symbol goes here"]],
    ["states with a misspelt because:", :campfire, "setup.rb", ":completed, :failed\n",
     ":completed, :failed, becuase: \"the job says so\"\n",
     ["states does not take becuase:. Did you mean because:? It takes: because:, about:, and values, but none of " \
      "this name, so that a misspelt reason never becomes a value"]],
    ["kinds with a misspelt about:", :accounting, "accounting.rb", "  one    :buyer,",
     "  kinds domestic: \"from here\", foreign: \"from abroad\", abuot: :customer\n  one    :buyer,",
     ["kinds does not take abuot:. Did you mean about:?"]],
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
    ["if: a list in place of the thing", :accounting, "accounting.rb", "by: :accountant, if: :issued",
     "by: :accountant, if: { [:owner, :invoice] => :nonsense }",
     ["if: {[:owner, :invoice] => :nonsense} is no condition. if: takes a name, { thing: :name }, a sentence, or " \
      "a list of those"]],
    ["if: another thing with nothing after it", :accounting, "accounting.rb", "by: :accountant, if: :issued",
     "by: :accountant, if: { invoice: nil }", ["if: {invoice: nil} is no condition. if: takes a name"]],
    ["step if: nil", :campfire, "rooms.rb", "\"enters the room's name\", if: :open", "\"enters the room's name\", if: nil",
     ["if: nil is no condition. if: on a step takes a kind, a state, a value of a feature, a flag or a role of the thing of its action"]],
    ["starts_as if: an unknown kind of another thing", :campfire, "rooms.rb",
     "starts_as :everything, if: { room: :direct }", "starts_as :everything, if: { room: :drect }",
     [":drect is not a kind", "in :room", "Did you mean :direct?"]],
    ["starts_as without a condition twice for the life", :campfire, "setup.rb",
     "  states :pending, :processing, :completed, :failed\n",
     "  states :pending, :processing, :completed, :failed\n  starts_as :processing\n  starts_as :failed\n",
     ["starts_as :failed has no condition, and neither has starts_as :processing (setup.rb:55)",
      ":import has one initial state, so leave one of the two out or say when it holds (if:, unless:)"], 56],
    ["starts_as without a condition twice for a feature", :campfire, "rooms.rb",
     "starts_as :everything, if: { room: :direct }", "starts_as :everything\n  starts_as :nothing",
     ["starts_as :nothing has no condition, and neither has starts_as :everything (rooms.rb:19)",
      ":membership has one initial value of :involvement, so leave one of the two out or say when it holds"], 20],
    ["the same starts_as without a condition written twice", :campfire, "setup.rb",
     "  states :pending, :processing, :completed, :failed\n",
     "  states :pending, :processing, :completed, :failed\n  starts_as :pending\n  starts_as :pending\n",
     ["starts_as :pending has no condition, and neither has starts_as :pending (setup.rb:55)",
      ":import has one initial state, so leave one of the two out"], 56],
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
    ["allow without a name", :campfire, "conversation.rb", "allow :member, if: :creator", "allow if: :creator",
     ["allow names at least one actor or role: allow :who"]],
    ["accessed_by without a name", :campfire, "rooms.rb", "accessed_by :member, :bot, through:", "accessed_by through:",
     ["accessed_by names at least one actor or role: accessed_by :who"]],
    ["in: nil", :accounting, "accounting.rb", "one sells to\", in: :company", "one sells to\", in: nil",
     ["in: nil says nothing; write what in: takes, or leave it out"]],
    ["allow: a second if:", :campfire, "conversation.rb", "by: [:member, :bot], if: :creator",
     "by: [:member, :bot], if: \"they are awake\", if: :creator",
     ["if: stands twice in one statement or list; only the last would count. Write each key once"]],
    ["states: a value twice", :campfire, "setup.rb", "  states :pending, :processing, :completed, :failed\n",
     "  states pending: \"it waits\", failed: \"it broke\", pending: \"it sleeps\"\n", ["pending: stands twice"]],
    ["allow: an unknown role", :campfire, "rooms.rb", "allow  :member, unless: :rooms_by_admins_only",
     "allow  :membr, unless: :rooms_by_admins_only", [":membr is not an actor or a role", "Did you mean :member?"]],
    ["never without a condition", :campfire, "conversation.rb",
     "never  if: \"it is a voice note\", unless: :voice_notes", "never  about: :voice_notes",
     ["never needs if: or unless:"]],
    ["if: an unknown kind", :campfire, "rooms.rb", "never  if: :direct,", "never  if: :drect,",
     [":drect is not a state, a kind, a value of a feature, a flag or a role in :room, nor a setting", "Did you mean :direct?"]],
    ["if: two kinds at once", :campfire, "rooms.rb", "never  if: :direct,", "never  if: [:direct, :open],",
     ["if: :direct and :open can never hold at once: :room is of one of its kinds at a time"]],
    ["if: and unless: the same", :accounting, "accounting.rb", "by: :accountant, if: :issued",
     "by: :accountant, if: :issued, unless: :issued", ["if: and unless: both say :issued, so this can never hold"]],
    ["if: two kinds of another thing at once", :campfire, "rooms.rb", "effect \"a level outside this list is not rejected\", if: { room: :direct }",
     "effect \"a level outside this list is not rejected\", if: [{ room: :direct }, { room: :open }]",
     ["if: {room: :direct} and {room: :open} can never hold at once: :room is of one of its kinds at a time"]],
    ["never twice with the same condition", :campfire, "conversation.rb",
     "never  if: \"it is a voice note\", unless: :voice_notes",
     "never  if: \"the attached file is larger than the set limit\"",
     ["never stands twice with the same conditions (conversation.rb:8); only one of them would count"]],
    ["a name of nothing that is shown", :accounting, "accounting.rb", "define :customer,", 'define :"\u200b\u202e",',
     ["define: holds :\"\\u200B\\u202E\", a name with nothing in it"]],
    ["a name with a character that is not shown", :accounting, "accounting.rb", "define :customer,",
     'define :"custom\u202eer",', ["define: holds :\"custom\\u202Eer\", a name with a character that is not shown (U+202E)"]],
    ["a sentence of nothing that is shown", :accounting, "accounting.rb",
     'define :customer, "a customer: a company or a person that one sells to"', 'define :customer, "\u202e\u200b"',
     ["the sentence is a quoted string that is not empty"]],
    ["allow twice with the same condition", :campfire, "conversation.rb", "allow :member, if: :creator",
     "allow :administrator, if: :creator\n  allow :administrator, if: :creator",
     ["allow: :administrator stands twice with the same conditions (conversation.rb:54)"], 55],
    ["allow twice, the second about something", :campfire, "conversation.rb", "allow :member, if: :creator",
     "allow :administrator, if: :creator\n  allow :administrator, if: :creator, about: :message",
     ["allow: :administrator stands twice with the same conditions (conversation.rb:54)", "with its about:"], 55],
    ["allow twice, for another reason and about something else", :campfire, "conversation.rb",
     "allow :member, if: :creator",
     "allow :administrator, if: :creator, because: \"they made it\", about: :message\n" \
     "  allow :administrator, if: :creator, because: \"it is theirs\", about: :custom_emoji",
     ["allow: :administrator stands twice with the same conditions (conversation.rb:54)",
      "with both reasons in one because: and the names of both in one about:, each once"], 55],
    ["allow twice, the longer list second, with a reason", :campfire, "conversation.rb", "allow :member, if: :creator",
     "allow :administrator, if: :creator\n" \
     "  allow :administrator, :member, if: :creator, because: \"b\"",
     ["allow: :administrator stands twice with the same conditions (conversation.rb:54)",
      "Write :administrator once, on a line of its own under the same conditions, with its reason"], 55],
    ["allow twice, the longer list second, about different things", :campfire, "conversation.rb",
     "allow :member, if: :creator",
     "allow :administrator, if: :creator, about: :message\n" \
     "  allow :administrator, :member, if: :creator, about: :custom_emoji",
     ["allow: :administrator stands twice with the same conditions (conversation.rb:54)",
      "Write :administrator once, on a line of its own under the same conditions, with the names of " \
      "both in one about:, each once"], 55],
    ["allow twice, the longer list second, with reasons and about different things", :campfire, "conversation.rb",
     "allow :member, if: :creator",
     "allow :administrator, if: :creator, because: \"a\", about: :message\n" \
     "  allow :administrator, :member, if: :creator, because: \"b\", about: :custom_emoji",
     ["allow: :administrator stands twice with the same conditions (conversation.rb:54)",
      "Write :administrator once, on a line of its own under the same conditions, with both reasons in one because: " \
      "and the names of both in one about:, each once"], 55],
    ["allow twice, the longer list first, with a reason", :campfire, "conversation.rb", "allow :member, if: :creator",
     "allow :administrator, :member, if: :creator\n" \
     "  allow :administrator, if: :creator, because: \"b\"",
     ["allow: :administrator stands twice with the same conditions (conversation.rb:54)",
      "Write :administrator once, on a line of its own under the same conditions, with its reason"], 55],
    ["allow twice, the longer list first, about different things", :campfire, "conversation.rb",
     "allow :member, if: :creator",
     "allow :administrator, :member, if: :creator, about: :message\n" \
     "  allow :administrator, if: :creator, about: :custom_emoji",
     ["allow: :administrator stands twice with the same conditions (conversation.rb:54)",
      "Write :administrator once, on a line of its own under the same conditions, with the names of " \
      "both in one about:, each once"], 55],
    ["allow twice, the longer list first, with reasons and about different things", :campfire, "conversation.rb",
     "allow :member, if: :creator",
     "allow :administrator, :member, if: :creator, because: \"a\", about: :message\n" \
     "  allow :administrator, if: :creator, because: \"b\", about: :custom_emoji",
     ["allow: :administrator stands twice with the same conditions (conversation.rb:54)",
      "Write :administrator once, on a line of its own under the same conditions, with both reasons in one because: " \
      "and the names of both in one about:, each once"], 55],
    ["never twice, about different things", :campfire, "conversation.rb",
     "never  if: \"it is a voice note\", unless: :voice_notes",
     "never  if: \"the attached file is larger than the set limit\", about: :message",
     ["never stands twice with the same conditions (conversation.rb:8)",
      "with the names of both in one about:, each once"]],
    ["never twice, the second with a reason and about something else", :campfire, "conversation.rb",
     "never  if: \"it is a voice note\", unless: :voice_notes",
     "never  if: \"the attached file is larger than the set limit\", because: \"it takes long\", about: :message",
     ["never stands twice with the same conditions (conversation.rb:8)",
      "with its reason and the names of both in one about:, each once"]],
    ["unless: an unknown setting", :campfire, "conversation.rb", "unless: :voice_notes", "unless: :voice_note",
     ["nor a setting, nor the word :creator or :own", "Did you mean :voice_notes?"]],
    ["if: with an unknown other thing", :campfire, "identity.rb", "by: :guest, if: { user: :active } do",
     "by: :guest, if: { usr: :active } do", [":usr is not a place, a thing or an actor", "Did you mean :user?"]],
    [":creator at a thing nobody creates", :campfire, "rooms.rb", "by: :member, if: :own do",
     "by: :member, if: :creator do", [":creator means nothing for :membership: no action creates it, directly or by an effect (creates:)"],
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
    ["sets: and clears: the same flag", :campfire, "notifications.rb", "changes: :membership, clears: :unread",
     "changes: :membership, sets: :unread, clears: :unread",
     ["sets: and clears: both name :unread; one effect either sets a flag or clears it"]],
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
    ["step if: outside the system", :campfire, "setup.rb", "step :operator, \"starts the installation on a server\"",
     "step :operator, \"starts the installation on a server\", if: :pending",
     ["if: means nothing on a step outside the system: there is no action whose thing it could be " \
      "about; the condition belongs in the step's sentence"]],
    ["step if: an empty list outside the system", :campfire, "identity.rb", "passes it to the person\"",
     "passes it to the person\", if: []", ["if: means nothing on a step outside the system"]],
    ["step unless:", :campfire, "setup.rb", "step :operator, \"starts the installation on a server\"",
     "step :operator, \"starts the installation on a server\", unless: :pending",
     ["step does not take unless:.", "It takes: if:, because:, about:"]],
    ["step without an action and a sentence", :campfire, "setup.rb",
     "step :operator, \"starts the installation on a server\"", "step :operator",
     ["a step needs an action or a sentence"]],
    ["step: the sentence before the action", :campfire, "conversation.rb", "step :member, :add_boost",
     "step :member, \"likes it\", :add_boost",
     ["the action stands before the sentence: step :member, :add_boost, \"likes it\""]],
    ["effect with a name after the sentence", :campfire, "conversation.rb", "effect \"disappears at once for everyone " \
     "who has the room open\"", "effect \"disappears at once\", :boost",
     ["effect takes one sentence and options, not also :boost"]],
    ["step: a list of actors", :campfire, "setup.rb", "step :operator, \"starts the installation on a server\"",
     "step [:operator, :administrator], \"starts the installation on a server\"",
     ["a step names one actor or role and one action, not a list; write one step for each"]],
    ["step: a list of actions", :accounting, "accounting.rb", "step :owner,      :mark_paid,",
     "step :owner, [:mark_paid, :issue],",
     ["a step names one actor or role and one action, not a list; write one step for each"]],
    ["journey through: with a typo", :campfire, "scenarios.rb", ":find_message]", ":find_mesage]",
     [":find_mesage is not a scenario", "Did you mean :find_message?"], 8],
    # status: marks a scenario the system does not do (yet); without it a scenario is done
    ["scenario status: an unknown mark", :accounting, "accounting.rb", "for the work done\" do",
     "for the work done\", status: :drafted do",
     ["status: takes :draft or :in_progress, not :drafted. Did you mean :draft? A scenario without status: is done"]],
    ["scenario status: :done", :campfire, "search.rb", "said in a conversation\" do",
     "said in a conversation\", status: :done do",
     ["leave status: :done out: a scenario without status: is done (the system does it)"]],
    ["scenario status: a list", :campfire, "conversation.rb", "to the people in a room\" do",
     "to the people in a room\", status: [:draft, :in_progress] do",
     ["status: takes :draft or :in_progress, not [:draft, :in_progress]. A scenario without status: is done"]],
    ["scenario status: a string", :accounting, "accounting.rb", "to another office\" do",
     "to another office\", status: \"in_progress\" do",
     ["status: takes :draft or :in_progress, not \"in_progress\". Did you mean :in_progress? A scenario without"]],
    ["scenario status: true", :campfire, "bots.rb", "about something from another system\" do",
     "about something from another system\", status: true do",
     ["status: takes :draft or :in_progress, not true. A scenario without status: is done"]],
    ["journey through: an empty list", :campfire, "scenarios.rb", "through: [:first_run, :invite_people, :post_message]",
     "through: []", ["through: [] says nothing; journey needs through: [scenarios in order]"], 4],
    ["journey with status:", :campfire, "scenarios.rb", "through: [:first_run, :invite_people, :post_message]",
     "through: [:first_run, :invite_people, :post_message], status: :draft",
     ["journey does not take status:.", "It takes: through:, because:, about:"], 4],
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
    ["if: a list that holds itself", :accounting, "accounting.rb", "by: :accountant, if: :issued",
     "by: :accountant, if: [:issued].tap { it << it }", ["if: holds a list that holds itself, so it has no end"]],
    ["in: at itself", :campfire, "conversation.rb", "or an emoji\", in: :message", "or an emoji\", in: :boost",
     [":boost does not live in itself (in:)"]],
    ["in: a circle", :accounting, "accounting.rb", "define :customer, \"a customer: a company or a person that one " \
     "sells to\", in: :company", "define :card, \"a card\", in: :customer\ndefine :customer, \"a customer\", in: :card",
     ["in: goes round in a circle: :card in: :customer (accounting.rb:26), :customer in: :card (accounting.rb:27)"]],
    ["role is: a circle", :campfire, "main.rb", "is: :member",
     "is: :keeper\n  role :keeper, \"keeps the keys\", is: :administrator",
     ["is: goes round in a circle: :administrator is: :keeper (main.rb:17), :keeper is: :administrator (main.rb:18)"]],
    ["a sentence that is not UTF-8", :accounting, "accounting.rb", "define :access, \"", "define :access, \"\\xFF",
     ["define: holds \"\\xFFthe right to enter a company", "which is no text in UTF-8"]],
    ["setting default: an object of Ruby", :campfire, "setup.rb", "default: true", "default: Object.new",
     ["default: holds #<Object>, an object of Ruby; a statement is made of names, sentences, numbers and lists of them"]],
    ["formula outside a rule", :accounting, "accounting.rb", "question \"May", "formula ->(a:) { a }\nquestion \"May",
     ["formula does not stand at the top level"]],
    ["example that disagrees with the formula", :accounting, "accounting.rb", "gives: 23r", "gives: 24r",
     ["the formula of :vat gives 23r, but the example says 24r"]],
    ["example with a decimal fraction", :accounting, "accounting.rb", "net: 100r,", "net: 100.0,",
     ["net: decimal fraction; write exact numbers, for example 0.23r"]],
    ["example with inputs the formula does not take", :accounting, "accounting.rb", "example net: 0.99r,",
     "example amount: 0.99r,", ["the formula of :vat does not take these inputs"]],
    ["example about: an unknown name", :accounting, "accounting.rb", "rate: 0.23r, gives: 23r",
     "rate: 0.23r, gives: 23r, about: :invoce", [":invoce is not a name in the spec", "Did you mean :invoice?"]],
    ["example about: a string", :accounting, "accounting.rb", "rate: 0.23r, gives: 23r",
     "rate: 0.23r, gives: 23r, about: \"invoice\"", ["about: \"invoice\" is not a name; a symbol goes here"]],
    ["example because: not a sentence", :accounting, "accounting.rb", "rate: 0.23r, gives: 23r",
     "rate: 0.23r, gives: 23r, because: 5", ["because: takes a quoted sentence that is not empty"]],
    ["example because: a list that holds itself", :accounting, "accounting.rb", "rate: 0.23r, gives: 23r",
     "rate: 0.23r, gives: 23r, because: [].tap { it << it }", ["because: holds a list that holds itself"]],
    ["formula with an input called because:", :accounting, "accounting.rb", "formula ->(net:, rate:) {",
     "formula ->(net:, rate:, because: 5) {",
     ["formula: because: cannot be an input: on an example because: is an option, so the formula would never get it"]],
    ["example with a misspelt because: under a formula that takes any input", :accounting, "accounting.rb",
     "formula ->(net:, rate:) { (net * rate).round(2) }\n  example net: 100r,  rate: 0.23r, gives: 23r",
     "formula ->(net:, rate:, **) { (net * rate).round(2) }\n  example net: 100r, rate: 0.23r, gives: 23r, becuase: \"so\"",
     ["example does not take becuase:. Did you mean because:? It takes: gives:, because:, about:, and inputs, but " \
      "none of this name, so that a misspelt reason never becomes an input"], 66],
    ["formula a second time", :accounting, "accounting.rb", "  example net: 100r,",
     "  formula ->(net:, rate:) { net * rate }\n  example net: 100r,",
     ["formula stands once in a rule (accounting.rb:65); a second way to calculate is another rule"]],
    ["formula that is not a formula", :accounting, "accounting.rb", "formula ->(net:, rate:) { (net * rate).round(2) }",
     "formula \"net * rate\"", ["formula takes a formula written as code"]],
    ["example the formula cannot calculate", :accounting, "accounting.rb", "example net: 0.99r, rate: 0.23r,",
     "example net: 0.99r, rate: \"0.23\",", ["the formula of :vat could not calculate this example (TypeError"]],
    ["about: a string", :campfire, "setup.rb", "about: :outgoing_mail\n", "about: \"outgoing_mail\"\n",
     ["about: \"outgoing_mail\" is not a name; a symbol goes here"]],
    ["about: nil in a list", :campfire, "setup.rb", "about: :outgoing_mail\n", "about: [:outgoing_mail, nil]\n",
     ["about: nil is not a name; a symbol goes here"]],
    ["role is: a string", :campfire, "main.rb", "is: :member", "is: \"member\"",
     ["is: \"member\" is not a name; a symbol goes here"]],
    # limit, per:, setting, default:, question
    ["limit: an unknown unit", :campfire, "conversation.rb", "16, :characters,", "16, :charactes,",
     [":charactes is not a unit", "Did you mean :characters?"]],
    ["limit: a number as a string", :campfire, "notifications.rb", "200, :characters", "\"200\", :characters",
     ["limit needs a number, not \"200\""]],
    ["limit below zero", :campfire, "notifications.rb", "200, :characters", "-200, :characters",
     ["limit needs a number that is not below zero, not -200"]],
    ["external with a blank sentence", :campfire, "main.rb",
     "external :web_page,     \"any page on the internet that someone pasted a link to in a message\"",
     "external :web_page, \"  \"", ["external: the name is a symbol", "string that is not empty"]],
    ["limit per: an unknown unit of time", :campfire, "identity.rb", "per: [15, :minutes]", "per: [15, :minute]",
     ["per: takes [number above zero, unit of time], not [15, :minute]", "Did you mean :minutes?"]],
    ["setting by: an unknown actor", :campfire, "setup.rb", "by: :operator, default: false",
     "by: :operatr, default: false", [":operatr is not an actor or a role", "Did you mean :operator?"], 3],
    ["setting with a typo in default:", :campfire, "setup.rb", "default: true", "defalt: true",
     ["setting does not take defalt:. Did you mean default:?"]],
    ["question about: an unknown name", :campfire, "bots.rb", "Is that intended?\", about: :bot",
     "Is that intended?\", about: :bto", [":bto is not a name in the spec", "Did you mean :bot"]],
    ["question without a question", :campfire, "bots.rb",
     "question \"A bot belongs to all open rooms, so it can read every one of them. Is that intended?\"",
     "question \"\"", ["question takes a question in quotes that is not empty"]],
    # recommended: and assumed: on a question: each a sentence that is not empty, never both, on no other word
    ["question recommended: an empty sentence", :accounting, "accounting.rb", "about: :book",
     "about: :book, recommended: \"\"", ["recommended: takes a quoted sentence that is not empty"]],
    ["question assumed: not a sentence", :accounting, "accounting.rb", "about: :book", "about: :book, assumed: :yes",
     ["assumed: takes a quoted sentence that is not empty"]],
    ["question assumed: nil", :accounting, "accounting.rb", "about: :book", "about: :book, assumed: nil",
     ["assumed: takes a quoted sentence that is not empty"]],
    ["question with both recommended: and assumed:", :accounting, "accounting.rb", "about: :book",
     "about: :book, recommended: \"no\", assumed: \"yes, as any issued one\"",
     ["question takes recommended: or assumed:, not both: recommended: is an answer nothing is built on, " \
      "assumed: what the code already does"]],
    ["recommended: on a rule", :accounting, "accounting.rb", "source: \"the VAT act\"",
     "source: \"the VAT act\", recommended: \"\"", ["rule does not take recommended:.",
                                                    "It takes: source:, because:, about:"]],
    ["assumed: on an action", :accounting, "accounting.rb", "by: :accountant, if: :issued",
     "by: :accountant, if: :issued, assumed: \"yes\"", ["action does not take assumed:.", "via:, because:, about:"]],
    ["question with a typo in recommended:", :accounting, "accounting.rb", "about: :book",
     "about: :book, recomended: \"no\"", ["question does not take recomended:. Did you mean recommended:?",
                                         "It takes: recommended:, assumed:, because:, about:"]],
    # the language itself
    ["a block after a word that does not open one", :campfire, "bots.rb", "Is that intended?\", about: :bot",
     "Is that intended?\", about: :bot do\n  define :lost, \"lost\"\nend", ["question does not open a block (do … end)"]],
    ["Ruby in a block that is not a statement", :campfire, "conversation.rb",
     "effect \"an image gets a thumbnail",
     "raise \"stop\"\n  effect \"an image gets a thumbnail",
     ["cannot be read as a statement of a spec (RuntimeError: stop)"]],
    ["a block that ends the program", :campfire, "conversation.rb",
     "effect \"an image gets a thumbnail",
     "exit\n  effect \"an image gets a thumbnail",
     ["cannot be read as a statement of a spec (SystemExit"]],
    ["a word with a typo", :campfire, "conversation.rb", "rule :typing_is_visible", "rul :typing_is_visible",
     ["there is no word rul. Did you mean rule?"]],
    # a file that is not a spec file: found before any file runs
    ["Ruby that does not parse", :campfire, "conversation.rb", "rule :typing_is_visible", "rule :typing_is_visible)",
     ["this is not valid Ruby (", "unexpected ')'"]],
    ["Ruby at the top level that is not a statement", :campfire, "conversation.rb", "rule :typing_is_visible",
     "raise \"stop\"\nrule :typing_is_visible",
     ["this is Ruby's raise, not a statement of a spec, and no file was run",
      "give the directory of the spec (usually vademecum/)"]],
    ["a file that ends the program", :campfire, "conversation.rb", "rule :typing_is_visible",
     "exit\nrule :typing_is_visible", ["this is Ruby's exit, not a statement of a spec"]],
    ["require at the top level", :accounting, "accounting.rb", "question \"May", "require \"json\"\nquestion \"May",
     ["this is Ruby's require, not a statement of a spec"]],
    ["a class at the top level", :campfire, "main.rb", "external :mail_server,",
     "class Mailer\nend\nexternal :mail_server,", ["this is a class, not a statement of a spec"]],
    ["a module at the top level", :accounting, "accounting.rb", "question \"May", "module Helpers; end\nquestion \"May",
     ["this is a module, not a statement of a spec"]],
    ["a method at the top level", :campfire, "conversation.rb", "rule :typing_is_visible",
     "def typing? = true\nrule :typing_is_visible", ["this is a method definition, not a statement of a spec"]],
    ["an assignment at the top level", :accounting, "accounting.rb", "question \"May", "rate = 0.23r\nquestion \"May",
     ["this is an assignment, not a statement of a spec"]],
    ["a call on an object at the top level", :campfire, "main.rb", "external :mail_server,",
     "Math.sqrt(4)\nexternal :mail_server,", ["this is a call on Math, not a statement of a spec"]],
    ["a statement under a condition", :accounting, "accounting.rb", "about: :book", "about: :book if true",
     ["this is a condition, not a statement of a spec"]],
    ["an unknown option", :campfire, "rooms.rb", "reads: :room, by: :member do", "reads: :room, who: :member do",
     ["action does not take who:.", "It takes: creates:"]]
  ].freeze

  # The main.rb of the vocabulary is the one directly in the directory of the spec, not one of a directory in it.
  def test_the_product_stands_in_the_main_of_the_spec_itself
    said = "product stands in the file main.rb, directly in the directory of the spec: that file describes the product roughly"
    Dir.mktmpdir("vademecum-main") do |dir|
      FileUtils.mkdir_p(File.join(dir, "b"))
      File.write(File.join(dir, "a.rb"), %(area :paper, "paper"\ndefine :sheet, "a sheet"\n))
      File.write(File.join(dir, "b", "main.rb"), %(product :notes, "a team's notes"\n))
      assert_equal "b/main.rb:1: #{said}", assert_raises(Vademecum::Error) { Vademecum.load(dir) }.message

      File.write(File.join(dir, "b", "main.rb"), %(area :ink, "ink"\ndefine :pen, "a pen"\n))
      File.write(File.join(dir, "main.rb"), %(product :notes, "a team's notes"\n))
      assert_equal %w[main.rb a.rb b/main.rb], Vademecum.load(dir).said.map(&:below).uniq, "main.rb first, then by path"
    end
  end

  # The name of the directory is a name, also where it would mean something as a pattern of file names.
  def test_a_directory_of_any_name_loads
    Dir.mktmpdir("vademecum-names") do |dir|
      ["g[1]", "g*", "g?", "{a,b}", "a\\b", "**", "[", " g ", "g.rb", "ż"].each do |name|
        FileUtils.mkdir_p(File.join(dir, name, "deep[2]"))
        File.write(File.join(dir, name, "main.rb"), %(product :notes, "a team's notes"\n))
        File.write(File.join(dir, name, "a.rb"), %(actor :writer, "somebody who writes"\n))
        File.write(File.join(dir, name, "deep[2]", "b.rb"), %(actor :reader, "somebody who reads"\n))
        assert_equal %w[main.rb a.rb deep[2]/b.rb], Vademecum.load(File.join(dir, name)).said.map(&:below), name
      end
      FileUtils.mkdir_p(File.join(dir, "empty[1]"))
      error = assert_raises(Vademecum::Error) { Vademecum.load(File.join(dir, "empty[1]")) }
      assert_equal "#{dir}/empty[1]: there are no spec files here", error.message
    end
  end

  def test_the_product_opens_main
    Dir.mktmpdir("vademecum-main") do |dir|
      File.write(File.join(dir, "main.rb"), %(actor :writer, "somebody who writes"\n))
      File.write(File.join(dir, "notes.rb"), %(product :notes, "a team's notes"\n))
      error = assert_raises(Vademecum::Error) { Vademecum.load(dir) }
      said = "product stands in the file main.rb, directly in the directory of the spec: that file describes the " \
             "product roughly"
      assert_equal "notes.rb:1: #{said}",
                   error.message

      File.write(File.join(dir, "main.rb"), %(actor :writer, "somebody who writes"\nproduct :notes, "a team's notes"\n))
      File.write(File.join(dir, "notes.rb"), %(actor :reader, "somebody who reads"\n))
      error = assert_raises(Vademecum::Error) { Vademecum.load(dir) }
      assert_equal "main.rb:2: product is the first statement of the file", error.message
    end
  end

  # A directory that holds more than a spec: loading stops at the file that is not one, before any file runs.
  def test_a_file_that_is_not_a_spec_is_not_run
    %w[a_helper.rb z_helper.rb].each do |stray|   # sorted before and after the spec file
      Dir.mktmpdir("vademecum-stray") do |dir|
        File.write(File.join(dir, "notes.rb"), <<~'RUBY')   # a spec whose question leaves a mark when the file runs
          actor :writer, "somebody who writes"
          question "Who reads the notes?#{File.write(File.join(__dir__, "spec-ran"), "") && ""}", about: :writer
        RUBY
        File.write(File.join(dir, stray), <<~'RUBY')
          # A helper that happens to sit next to the spec.

          File.write(File.join(__dir__, "stray-ran"), "this file was run")
        RUBY
        error = assert_raises(Vademecum::Error, stray) { Vademecum.load(dir) }
        assert_equal "#{stray}:3: #{NO_SPEC}", error.message
        assert_empty Dir.children(dir) - ["notes.rb", stray], "#{stray}: nothing ran"
      end
    end
  end

  # A spec file whose only statement is misspelt is a spec file with a mistake in it: told to take the file out, an
  # agent would delete a fact for a typing mistake. A near miss of a word is enough to make it one.
  def test_a_file_of_misspelt_words_is_still_a_spec_file
    Dir.mktmpdir("vademecum-typo") do |dir|
      File.write(File.join(dir, "main.rb"), %(product :shop, "a shop"\n))
      File.write(File.join(dir, "questions.rb"), %(qestion "is it open on Sundays?"\n))
      error = assert_raises(Vademecum::Error) { Vademecum.load(dir) }
      assert_equal "questions.rb:1: there is no word qestion. Did you mean question?", error.message

      File.write(File.join(dir, "questions.rb"), %(threads 1, 5\nqestion "is it open on Sundays?"\n))
      error = assert_raises(Vademecum::Error) { Vademecum.load(dir) }
      assert_equal "questions.rb:2: there is no word qestion. Did you mean question?", error.message,
                   "the first near miss is named, not the first statement"
    end
  end

  # A file with no word of the vocabulary at its top level, and no near miss of one, is not a spec file, whatever it
  # says: the message is about the directory, not about a misspelt word. One word is enough to make it a spec file.
  def test_a_file_without_a_word_is_not_a_spec_file
    Dir.mktmpdir("vademecum-wrong-dir") do |dir|
      FileUtils.mkdir_p(File.join(dir, "config"))
      File.write(File.join(dir, "config", "puma.rb"), "# Puma, the web server\nthreads 1, 5\nport 3000\n")
      error = assert_raises(Vademecum::Error) { Vademecum.load(dir) }
      assert_equal "config/puma.rb:2: #{NO_SPEC}", error.message

      File.write(File.join(dir, "config", "puma.rb"), %(actor :guest, "a guest"\nthreads 1, 5\n))
      error = assert_raises(Vademecum::Error) { Vademecum.load(dir) }
      assert_match(/\Aconfig\/puma\.rb:2: there is no word threads\./, error.message)

      File.write(File.join(dir, "main.rb"), %(product :hotel, "a hotel"\n))
      File.write(File.join(dir, "config", "puma.rb"), %(actor :guest, "a guest"\n))
      File.write(File.join(dir, "empty.rb"), "")
      File.write(File.join(dir, "notes.rb"), "# Nothing here yet.\n")
      assert_kind_of Vademecum::Book, Vademecum.load(dir), "an empty file, or one of comments only, is no mistake"
    end
  end

  # Two files of one name in different directories: the message says which one, by its path below the directory given.
  def test_a_file_is_named_by_its_path_below_the_directory_given
    Dir.mktmpdir("vademecum-paths") do |dir|
      FileUtils.mkdir_p([File.join(dir, "billing"), File.join(dir, "rooms")])
      File.write(File.join(dir, "main.rb"), %(product :chat, "a team chat"\n))
      File.write(File.join(dir, "billing", "rules.rb"), %(rule :fair, "prices are the same for everyone"\n))
      File.write(File.join(dir, "rooms", "rules.rb"), %(actor :guest, "a guest"\nRATE = 5\n))
      error = assert_raises(Vademecum::Error) { Vademecum.load(dir) }
      assert_equal "rooms/rules.rb:2: this is an assignment, not a statement of a spec, and no file was run. #{EVERY}",
                   error.message
      error = assert_raises(Vademecum::Error) { Vademecum.load(File.join(dir, "rooms", "rules.rb")) }   # one file
      assert_match(/\Arules\.rb:2: this is an assignment/, error.message)
    end
  end

  # A file that cannot be read stops loading with one line; a directory whose name ends in .rb is no file, and skipped.
  def test_a_file_that_cannot_be_read_is_named_in_one_line
    Dir.mktmpdir("vademecum-unreadable") do |dir|
      File.write(File.join(dir, "main.rb"), %(product :notes, "a team's notes"\nactor :writer, "somebody who writes"\n))
      FileUtils.mkdir_p(File.join(dir, "old.rb"))
      assert_kind_of Vademecum::Book, Vademecum.load(dir)

      File.symlink(File.join(dir, "gone.rb"), File.join(dir, "dangling.rb"))
      error = assert_raises(Vademecum::Error) { Vademecum.load(dir) }
      assert_equal "dangling.rb: this file cannot be read (No such file or directory); fix it, or take it out of " \
                   "the directory of the spec", error.message
      File.delete(File.join(dir, "dangling.rb"))

      next if Process.uid.zero?   # root reads a file whatever its mode says

      File.write(File.join(dir, "locked.rb"), %(actor :reader, "somebody who reads"\n))
      File.chmod(0o000, File.join(dir, "locked.rb"))
      error = assert_raises(Vademecum::Error) { Vademecum.load(dir) }
      assert_equal "locked.rb: this file cannot be read (Permission denied); fix it, or take it out of the " \
                   "directory of the spec", error.message
    end
  end

  def test_each_mistake_stops_at_its_line_with_a_hint
    assert_operator CONTROLS.size, :>=, 35
    failures = CONTROLS.filter_map { |control| verdict(*control) }
    assert_empty failures, "\n#{failures.join("\n")}"
  end

  # A thing whose in: is a list, refused at its own line, has no place, so no check says of a true statement that it is
  # wrong: not of the accessed_by that belongs through the thing, nor of an also_outside: about it or what lives in it.
  def test_a_list_in_in_is_the_only_mistake_said
    refused = "in: takes one name, not a list; a thing lives in exactly one place or thing"
    start = <<~RUBY
      product :shop, "a shop"
      actor :buyer, "somebody who buys"
      place :hall, "where the goods stand" do
        accessed_by :buyer, through: :pass
      end
    RUBY
    pass = %(define :pass, "a pass", in: :hall, of: :buyer\n)
    take = "action :take, \"to take a jar\", reads: :jar, by: :buyer, also_outside: true\n"
    { 'define :pass, "a pass", in: [:hall], of: :buyer' => 6,
      %(#{pass}#{take}define :jar, "a jar", in: [:hall, :pass]) => 8,
      %(#{pass}#{take}define :jar, "a jar", in: :box\ndefine :box, "a box", in: [:hall, :pass]) => 9 }.each do |more, at|
      assert_equal ["s.rb:#{at}: #{refused}"], mistakes("#{start}#{more}\n"), more
    end
    # Where no list stands in the way, both are said as before.
    assert_equal ["s.rb:4: :pass must stand in: :hall and be somebody's (of:) for anyone to belong through it"],
                 mistakes(%(#{start}define :pass, "a pass", of: :buyer\n))
    assert_equal ["s.rb:7: also_outside: means nothing: :jar does not live in any place"],
                 mistakes(%(#{start}#{pass}#{take}define :jar, "a jar"\n))
  end

  # An argument is any expression of Ruby, so a list that holds itself can be written. Whatever is written, loading ends
  # with one error at its line, never with a backtrace; what the free values of a spec may hold is in data_test.rb.
  def test_no_value_ends_loading_with_a_backtrace
    odd = { "[:sale].tap { it << it }" => "a list that holds itself", "{}.tap { it[:sale] = it }" => "a { … } that holds itself",
            "[{}].tap { it[0][:sale] = it }" => "a list that holds itself", "{}.tap { it[it] = :open }" => "a { … } that holds itself",
            "4000.times.inject(:open) { |all, _| [all] }" => "lists too deep in one another",
            "BasicObject.new" => "#<BasicObject>, an object of Ruby", "Class.new { def inspect = raise }.new" => "an object of Ruby",
            "Class.new { def hash = raise }.new" => "an object of Ruby" }
    PLACES.each do |option, (statement, line)|
      odd.each do |written, said|
        found = mistakes("#{SHOP}#{format(statement, written)}\n")
        assert_equal 1, found.size, "#{statement} with #{written}: #{found}"
        assert_match(/\As\.rb:#{SHOP.lines.size + line}: #{option}: holds .*#{Regexp.escape(said)}/, found.first, written)
      end
    end
  end

  # A free value is a number, a sentence, a name, true, false, nothing at all, a range from one of those to another, or
  # lists and { … } of those: what data has a form for. Any other object may do anything when an answer compares or shows it.
  def test_a_free_value_is_no_other_object_of_ruby
    free = { "source" => ['rule :x, "x", source: %s', 1], "default" => ['setting :x, "x", default: %s', 1],
             "a" => ["rule :x, \"x\" do\n  formula ->(a:) { 1 }\n  example a: %s, gives: 1\nend", 3],
             "gives" => ["rule :x, \"x\" do\n  formula ->(a:) { 1 }\n  example a: 1, gives: %s\nend", 3] }
    odd  = { "Class.new { def ==(_) = raise }.new" => "#<#<Class>>", "BasicObject.new" => "#<BasicObject>", "[1]..[2]" => "[1]..[2]",
             "Class.new(String) { def ==(_) = raise }.new(\"x\")" => '"x"', "Class.new(Numeric).new" => "#<#<Class>>",
             "Class.new(Array) { def each = raise }.new" => "[]", "5i" => "(0+5i)", "-> { 1 }" => "->(…) { … }", "Object" => "Object",
             "[1, { a: Object.new }]" => "#<Object>", "{ Object.new => 1 }" => "#<Object>",
             # Of a kind a spec is made of, but with a method of its own, which could do anything.
             '"x".dup.tap { |s| def s.==(_) = raise }' => '"x"', "[2].tap { |l| def l.hash = raise }" => "[2]",
             "{ a: 1 }.tap { |h| def h.each = raise }" => "{a: 1}", "[\"x\".dup.tap { |s| def s.to_s = raise }]" => '"x"' }
    free.each do |option, (statement, line)|
      odd.each do |written, shown|
        said = "s.rb:#{SHOP.lines.size + line}: #{option}: holds #{shown}, an object of Ruby; a statement is made of names, " \
               "sentences, numbers and lists of them"
        assert_equal [said], mistakes("#{SHOP}#{format(statement, written)}\n"), "#{option} #{written}"
      end
    end
    ["nil", "true", "7", "0.5", "1/3r", ":days", '"seven"', "[1, [:a, { b: 2r }]]", "[1].tap { it << it }", "Float::INFINITY"].each do |fine|
      book = loads("#{SHOP}setting :x, \"x\", default: #{fine}\n")
      assert_includes book.about(:x), "default: "
      assert book.about(:sale)
    end
  end

  # Between 1 and 3, from 1 up, from Monday to Friday: a range is a free value, printed as it is written. It is one only
  # there, and only between numbers, names or sentences.
  def test_a_range_is_a_free_value_and_nothing_else
    { "1..3" => "1..3", "1...3" => "1...3", "1.." => "1..", "..3" => "..3", "0.5..1" => "0.5..1", '"08:00".."16:00"' => '"08:00".."16:00"',
      ":monday..:friday" => ":monday..:friday", "[1..3, 5]" => "[1..3, 5]" }.each do |written, shown|
      book = loads("#{SHOP}setting :x, \"x\", default: #{written}\n")
      assert book.about(:x).end_with?("default: #{shown}"), written
      plain = JSON.parse(book.data)["settings"].last["default"]
      assert_equal written.start_with?("[") ? [{ "ruby" => "1..3" }, 5] : { "ruby" => shown }, plain, written
    end
    assert loads("#{SHOP}rule :x, \"x\" do\n  formula ->(days:) { days.sum }\n  example days: 1..3, gives: 6\nend\n")
    odd = ", an object of Ruby; a statement is made of names, sentences, numbers and lists of them"
    { "default: nil..nil" => "nil..nil", "default: Class.new(Range).new(1, 2)" => "1..2", "default: Time.at(0).utc..Time.at(1).utc" => "1970-01-01 00:00:00 UTC",
      "by: :a..:b" => ":a..:b", "about: [1..2]" => "1..2" }.each do |written, shown|
      assert_equal ["s.rb:11: #{written[/\w+/]}: holds #{shown}#{odd}"], mistakes("#{SHOP}setting :x, \"x\", #{written}\n")
    end
    assert_equal ['s.rb:11: default: holds "\xFF", which is no text in UTF-8; names and sentences are written in UTF-8'],
                 mistakes(%(#{SHOP}setting :x, "x", default: "a".."\\xFF"\n))
  end

  # A sentence of spaces says no more than an empty one, wherever a sentence is asked for.
  def test_a_blank_sentence_is_refused_like_an_empty_one
    box = "define :box, \"a box\" do\n  %s\nend\n"
    act = "action :x, \"x\", on: :sale, by: :clerk do\n  %s\nend\n"
    ['define :x, %s', 'scenario :x, :clerk, %s', 'define :x, "x", because: %s', 'question %s', 'question "x?", recommended: %s',
     'rule :x, "x", source: %s', 'action :x, "x", on: :sale, by: :clerk, if: %s', 'action :x, "x", on: :sale, by: :clerk, unless: [:open, %s]',
     format(box, "one :x, %s"), format(box, "flag :x, %s"), format(box, "kinds a: \"a\", b: %s"), format(box, "states :x, %s, :a, :b"),
     format(box, "states :x, \"x\", a: \"a\", b: %s"), format(act, "effect %s"), "effect :sell, %s", "scenario :x, :clerk, \"x\" do\n  step :clerk, %s\nend\n",
     "scenario :x, :clerk, \"x\" do\n  step :clerk, :sell, %s\nend\n"].each do |statement|
      empty = mistakes("#{SHOP}#{format(statement, '""')}\n")
      ['" "', '"\t\n"', '"\u00A0"'].each do |blank|
        found = mistakes("#{SHOP}#{format(statement, blank)}\n")
        assert_equal empty.map { it.sub('""', "…") }, found.map { it.sub(/"(\\[tn]|[[:space:]])+"/, "…") }, statement
      end
      # Nor does one of nothing but characters that are not shown say anything.
      ['"\u202e"', '"\u200b \u200d"', '"\e\u0000"', '"\u00ad\ufeff"', '"\u2066\t\u2069"'].each do |blank|
        found = mistakes("#{SHOP}#{format(statement, blank)}\n")
        assert_equal empty.map { it.sub('""', "…") }, found.map { it.sub(/"(\\[et0uUx{}\h]+|[^"a-z])+"/, "…") }, statement
      end
    end
    assert loads("#{SHOP}define :x, \"\\u202ea\"\n"), "one that holds something else too says it"
  end

  # A name of nothing, or of spaces, shows in no answer: refused wherever a name may stand, also in a free value.
  def test_a_blank_name_is_refused
    box = "define :box, \"a box\" do\n  %s\nend"
    { "define %s, \"x\"" => [11, "define"], "actor :x, \"x\" do\n  role %s, \"x\"\nend" => [12, "role"],
      format(box, "kinds :a, %s") => [12, "kinds"], format(box, "states %s, \"x\", :a, :b") => [12, "states"],
      format(box, "flag %s, \"x\"") => [12, "flag"], format(box, "one %s, \"x\"") => [12, "one"],
      "define :x, \"x\", in: %s" => [11, "in"], "action :x, \"x\", on: :sale, by: [:clerk, %s]" => [11, "by"],
      "setting :x, \"x\", default: [1, %s]" => [11, "default"], "question \"x?\", about: %s" => [11, "about"],
      "define :x, \"x\" do\n  kinds a: \"a\", %s => \"b\"\nend" => [12, "kinds"] }.each do |statement, (line, said)|
      [':""', ':" "', ':"\u00a0\n"', ':"\u202e"', ':"\u2066 \u2069"', ':"\e\u0000"', ':"\u200b"', ':"\u200d\u2060\ufeff\u00ad"',
       ':"\u200f\u061c"', ':"\u3164"'].each do |blank|
        found = mistakes("#{SHOP}#{format(statement, blank)}\n")
        assert_equal 1, found.size, found.inspect
        assert_match(/\As\.rb:#{line}: #{said}: holds :"[ -~&&[^"]]*", a name with nothing in it\z/, found.first, statement)
      end
    end
    assert_equal ["s.rb:11: define: holds :\"\\u200B\\u202E\", a name with nothing in it"],
                 mistakes("#{SHOP}define :\"\\u200b\\u202e\", \"x\"\n"), "what cannot be seen is said as Ruby writes it"
  end

  # The rules of the vocabulary say what a name holds, and that a line said twice is refused.
  def test_the_vocabulary_says_what_a_name_holds_and_that_a_line_stands_once
    words = File.read(File.join(__dir__, "..", "docs", "words.md"), encoding: Encoding::UTF_8).split.join(" ")
    assert_includes words, "A name holds no character that is not shown, such as a zero-width space or a tab: it would " \
                           "read as another name does."
    assert_includes words, "In one action a second `allow` line for the same name with the same " \
                           "conditions is refused, and so is a second `never` line with the same conditions."
  end

  # A name with a character that is not shown reads in every answer as another name does, and nobody can type it: each
  # such character is named, wherever a name may stand. A line break is a space, and a space of another kind is seen.
  def test_a_name_with_a_character_that_is_not_shown_is_refused
    said = ->(it) { ", a name with a character that is not shown (#{it}); write the name without it" }
    { "\\u202e" => "U+202E", "\\u2066" => "U+2066", "\\u200b" => "U+200B", "\\u200d" => "U+200D", "\\ufeff" => "U+FEFF",
      "\\u00ad" => "U+00AD", "\\u200f" => "U+200F", "\\e" => "U+001B", "\\t" => "U+0009", "\\u0000" => "U+0000",
      "\\u202e\\e\\u202e" => "U+202E, U+001B" }.each do |written, codes|
      name = ":\"ż#{written}l\""
      { "define %s, \"x\"" => [11, "define"], "actor :x, \"x\" do\n  role %s, \"x\"\nend" => [12, "role"],
        "define :x, \"x\" do\n  states :a, %s\nend" => [12, "states"],
        "define :x, \"x\" do\n  kinds a: \"a\", %s => \"b\"\nend" => [12, "kinds"], "define :x, \"x\", in: %s" => [11, "in"],
        "define :x, \"x\" do\n  one %s\nend" => [12, "one"], "action :x, \"x\", on: :sale, by: [:clerk, %s]" => [11, "by"],
        "action :x, \"x\", on: :sale, by: :clerk, if: { sale: %s }" => [11, "if"], "question \"x?\", about: %s" => [11, "about"],
        "scenario :x, :clerk, \"x\" do\n  step :clerk, %s\nend" => [12, "step"] }.each do |statement, (line, word)|
        found = mistakes("#{SHOP}#{format(statement, name)}\n")
        shown = written.sub("\\ufeff", "\\uFEFF").gsub(/\\u\h+/) { "\\u#{it[2..].upcase}" }
        assert_equal ["s.rb:#{line}: #{word}: holds :\"ż#{shown}l\"#{said.(codes)}"], found, statement
      end
    end
    ['a\nb', 'a\r\nb', 'a\u0085b', 'a\u2028b', 'a\u00a0b', 'a\u3000b', '\u0645\u0645', '.'].each do |name|
      assert loads("#{SHOP}define :\"#{name}\", \"x\"\n"), name
    end
    assert loads("#{SHOP}define :x, \"a\\u202e\\e\\u200b\"\nquestion \"\\u200da?\", assumed: \"b\\t\"\n"), "a sentence may hold them"
  end

  # A name twice in one list says nothing the first time did not. A journey is another matter: it may go through one
  # scenario twice, and its order says when.
  def test_a_name_twice_in_one_list_is_refused
    act = "action :x, \"x\", on: :sale, by: :clerk"
    { "action :x, \"x\", on: :sale, by: [:clerk, :clerk]" => [11, "by: :clerk"], "#{act}, if: [:open, \"x\", :open]" => [11, "if: :open"],
      "#{act}, unless: { sale: [:open, :closed, :open] }" => [11, "unless: :open"], "question \"x?\", about: [:sale, :sale]" => [11, "about: :sale"],
      "action :x, \"x\", changes: :sale, from: [:open, :open], to: :closed, by: :clerk" => [11, "from: :open"],
      "action :x, \"x\", on: :sale do\n  allow :clerk, :clerk\nend" => [12, "allow: :clerk"],
      "place :x, \"x\" do\n  accessed_by :clerk, :clerk\nend" => [12, "accessed_by: :clerk"],
      "define :x, \"x\", of: [:clerk, :clerk]" => [11, "of: :clerk"],
      "define :x, \"x\" do\n  kinds :a, :b, about: [:sale, :sale]\nend" => [12, "about: :sale"],
      "define :x, \"x\" do\n  states :a, :b, about: [:sale, :till, :sale]\nend" => [12, "about: :sale"],
      "rule :x, \"x\" do\n  formula ->(a:) { a }\n  example a: 1, gives: 1, about: [:sale, :sale]\nend" => [13, "about: :sale"],
      "#{act} do\n  effect \"y\", only: [:open, :open]\nend" => [12, "only: :open"] }.each do |statement, (line, what)|
      assert_equal ["s.rb:#{line}: #{what} stands twice in one statement or list; only one of them would count. Write each name once"],
                   mistakes("#{SHOP}#{statement}\n")
    end
    # A sentence, or a condition on another thing, twice in one list of conditions.
    { "if: [\"a\", \"a\"]" => ["if: \"a\"", "sentence"], "unless: [\"a\", :open, \"a\"]" => ["unless: \"a\"", "sentence"],
      "if: [{ sale: :open }, { sale: :open }]" => ["if: {sale: :open}", "condition"] }.each do |held, (what, kind)|
      said = "#{what} stands twice in one statement or list; only one of them would count. Write each #{kind} once"
      ["#{act}, %s", "action :x, \"x\", on: :sale do\n  allow :clerk, %s\nend", "#{act} do\n  never %s\nend",
       "#{act} do\n  effect \"y\", %s\nend", "define :x, \"x\" do\n  states :a, :b\n  starts_as :b, %s\nend"].each do |statement|
        found = mistakes("#{SHOP}#{format(statement, held)}\n")
        assert_equal [said], found.map { it.sub(/\As\.rb:\d+: /, "") }, statement
      end
    end
    # Where only names go, a sentence is the mistake, and it is said, not that it stands there twice.
    assert_equal ["s.rb:11: \"clerk\" is not a name; a symbol goes here"],
                 mistakes("#{SHOP}action :x, \"x\", on: :sale, by: [\"clerk\", \"clerk\"]\n")
    assert_equal ["s.rb:11: a condition is a name or a sentence that is not empty"],
                 mistakes("#{SHOP}#{act}, if: [\"\", \"\"]\n")
    assert loads("#{SHOP}rule :x, \"x\", source: [\"a\", \"a\"]\nsetting :y, \"y\", default: [\"a\", \"a\"]\n")
    day = "scenario :y, :clerk, \"to sell\" do\n  step :clerk, :sell\nend\njourney :day, :clerk, \"a day\", through: [:y, :y]\n"
    assert_includes loads(SHOP + day).scenario(:day), "2. :y: to sell"
    assert loads("#{SHOP}setting :x, \"x\", default: [:a, :a]\n"), "a free value is as it is"
    assert loads(%(#{SHOP}action :x, "x", on: :sale, by: :clerk, if: [{ sale: :open }, :open]\n))
  end

  # Where an option takes one name, a list is the mistake, whatever it holds: with each name written once it would be
  # refused all the same.
  def test_a_list_is_refused_as_one_where_one_name_goes
    act = "action :x, \"x\", on: :sale, by: :clerk"
    { "place :x, \"x\", in: [%s] do\n  accessed_by :clerk\nend" => [11, "in: takes one name, not a list; a thing lives in exactly one place or thing"],
      "define :x, \"x\", in: [%s]" => [11, "in: takes one name, not a list; a thing lives in exactly one place or thing"],
      "place :x, \"x\" do\n  accessed_by :clerk, through: [%s]\nend" => [12, "through: takes one name, not a list"],
      "define :x, \"x\" do\n  one :y, \"y\", is: [%s]\nend" => [12, "is: takes one name, not a list"],
      "define :x, \"x\" do\n  many :y, \"y\", is: [%s]\nend" => [12, "is: takes one name, not a list"],
      "define :x, \"x\" do\n  one :y, \"y\", optional: [%s]\nend" => [12, "optional: takes only true: one or none"],
      "actor :x, \"x\" do\n  role :y, \"y\", is: [%s]\nend" => [12, "is: takes one name, not a list"],
      "#{act}, via: [%s]" => [11, "via: takes one name, not a list"], "event :x, \"x\", on: :sale, via: [%s]" => [11, "via: takes one name, not a list"],
      "#{act}, also_outside: [%s]" => [11, "also_outside: takes only true"],
      "#{act} do\n  effect \"y\", via: [%s]\nend" => [12, "via: takes one name, not a list; write one effect for each outside service"],
      "scenario :x, :clerk, \"x\", status: [%s] do\n  step :clerk, :sell\nend" => [11, "status: takes :draft or :in_progress, not "],
      "limit :x, \"x\", 1, :attempts, per: [%s]" => [11, "per: takes [number above zero, unit of time], not "],
      **Vademecum::CRUD.to_h { |key| ["event :x, \"x\", #{key}: [%s]", [11, "#{key}: takes one name, not a list; write one event for each thing"]] },
      **%w[creates changes deletes].to_h do |key|
        ["#{act} do\n  effect \"y\", #{key}: [%s]\nend", [12, "#{key}: takes one name, not a list; write one effect for each thing"]]
      end }.each do |statement, (line, said)|
      [":sale", ":sale, :sale", ":sale, :till", '"sale", "sale"', "nil, :sale", "{ sale: [:open, :open] }"].each do |held|
        found = mistakes("#{SHOP}#{format(statement, held)}\n")
        assert_equal 1, found.size, "#{statement} #{held}: #{found}"
        assert found.first.start_with?("s.rb:#{line}: #{said}"), "#{statement} #{held}: #{found}"
      end
    end
  end

  # Of a key written twice Ruby drops the first, so that is where the reader is sent: what stands there would be lost.
  # Of several such keys the one that stands first is said.
  def test_a_key_written_twice_is_said_where_it_stands_first
    said = ->(line, key) { ["s.rb:#{line}: #{key}: stands twice in one statement or list; only the last would count. Write each key once"] }
    act  = "action :x, \"x\", on: :sale,\n  if: :open,\n  %s,\n  if: :closed\n"
    assert_equal said.(12, "if"), mistakes(SHOP + format(act, "by: :clerk"))
    assert_equal said.(12, "if"), mistakes(SHOP + format(act, "by: :clerk,\n  by: :clerk"))
    assert_equal said.(12, "if"), mistakes(SHOP + format(act, "if: :late,\n  by: :clerk"))
    assert_equal said.(13, "open"), mistakes("#{SHOP}define :x, \"x\" do\n  states(\n    open: \"o\", shut: \"s\",\n    shut: \"s\", open: \"o\"\n  )\nend\n")
  end

  # The same possibility written twice: the second allow line says nothing that the first did not.
  def test_an_allow_line_twice_with_the_same_conditions_is_refused
    guest = "actor :guest, \"a guest\"\n"
    act = ->(*lines) { "#{SHOP}#{guest}action :x, \"x\", on: :sale do\n#{lines.map { "  allow #{it}\n" }.join}end\n" }
    said = "s.rb:14: allow: :clerk stands twice with the same conditions (s.rb:13); only one of them would count. " \
           "Write each name once"
    [[":clerk", ":clerk"], [":clerk, if: :open", ":clerk, if: :open"], [":clerk, :guest", ":clerk"],
     [":clerk, if: [:open, \"x\"]", ":clerk, if: [\"x\", :open], because: \"so\""], [":clerk, if: :open", ":clerk, if: [:open]"],
     [":clerk, also_outside: true", ":clerk, also_outside: true"], [":clerk, unless: :open", ":clerk, unless: :open"]].each do |lines|
      more = ", with its reason" if lines.last.include?("because:")
      assert_equal ["#{said}#{more}"], mistakes(act.(*lines)), lines.inspect
    end
    [[":clerk", ":guest"], [":clerk", ":clerk, if: :open"], [":clerk, if: :open", ":clerk, unless: :open"],
     [":clerk, if: :open", ":clerk, if: :closed"], [":clerk, if: :open", ":clerk, if: :open, also_outside: true"]].each do |lines|
      assert loads(act.(*lines)), lines.inspect
    end
    assert_equal 2, mistakes(act.(":clark", ":clark")).size, "a name that is refused is not said to stand twice"
  end

  # A second line that differs only in its reason says something the first does not: the reason. It is not to be lost.
  def test_the_reason_of_a_line_that_stands_twice_has_a_place
    act = lambda do |*lines|
      "#{SHOP}actor :guest, \"a guest\"\naction :x, \"x\", on: :sale#{", by: :clerk" if lines.first.start_with?("never")} do\n" \
        "#{lines.map { "  #{it}\n" }.join}end\n"
    end
    ["allow :clerk, if: :open", "never if: :open"].each do |line|
      each = line.start_with?("allow") ? "Write each name once" : "Write each never once"
      told = ->(*lines) { mistakes(act.(*lines)).map { it[/#{each}.*/] } }
      assert_equal ["#{each}, with both reasons in one because:"], told.("#{line}, because: \"a\"", "#{line}, because: \"b\"")
      assert_equal ["#{each}, with its reason"], told.(line, "#{line}, because: \"b\"")
      [["#{line}, because: \"a\"", line], ["#{line}, because: \"a\"", "#{line}, because: \"a\""]].each do |lines|
        assert_equal [each], told.(*lines), "no reason would be lost"
      end
      ["#{line}, because: \"a, and b\"", "#{line}, because: \"b\""].each { |right| assert loads(act.(right)), right }
    end
    assert_equal 2, mistakes(act.("allow :clerk, :guest", "allow :clerk, \"guest\", because: \"b\"")).size
  end

  # Nor is what the second line is about. What the message says is done here to the letter: the one line that is left
  # loads, and says both reasons and all the names.
  def test_what_a_line_that_stands_twice_is_about_has_a_place
    act = lambda do |line|
      "#{SHOP}actor :guest, \"a guest\"\n" \
        "action :x, \"x\", on: :sale#{", by: :clerk" if line.start_with?("never")} do\n  #{line}\nend\n"
    end
    # What the first line says and what the second does; what the message says of them; the one line it asks for.
    one, two, both = "about: :sale", "about: :till", "the names of both in one about:, each once"
    told = {
      ["", one] => ["its about:", one], [one, one] => [nil, one], [one, ""] => [nil, one],
      [one, two] => [both, "about: [:sale, :till]"],
      [one, "about: [:till, :sale]"] => ["its about:", "about: [:till, :sale]"],
      ["about: [:sale, :till]", two] => [nil, "about: [:sale, :till]"],
      ["about: [:sale, :clerk]", "about: [:sale, :till]"] => [both, "about: [:sale, :clerk, :till]"],
      ["", "because: \"b\", #{one}"] => ["its reason and its about:", "because: \"b\", #{one}"],
      ["because: \"a\"", "because: \"b\", #{one}"] =>
        ["both reasons in one because: and its about:", "because: \"a, and b\", #{one}"],
      [one, "because: \"b\", #{two}"] => ["its reason and #{both}", "because: \"b\", about: [:sale, :till]"],
      ["because: \"a\", #{one}", "because: \"b\", #{two}"] =>
        ["both reasons in one because: and #{both}", "because: \"a, and b\", about: [:sale, :till]"],
      ["because: \"a\", #{one}", "because: \"a\", #{two}"] => [both, "because: \"a\", about: [:sale, :till]"]
    }
    ["allow :clerk, if: :open", "never if: :open"].each do |start|
      each = "Write each #{start.start_with?("allow") ? "name" : "never"} once"
      line = ->(more) { more.empty? ? start : "#{start}, #{more}" }
      told.each do |(first, second), (said, right)|
        found = mistakes(act.("#{line.(first)}\n  #{line.(second)}"))
        assert_equal ["#{each}#{", with #{said}" if said}"], found.map { it[/#{each}.*/] },
                     [start, first, second].inspect
        answer = loads(act.(line.(right))).who(:x)
        right.scan(/(?<=because: ").*(?=")|:(?!\s)\w+/).each { assert_includes answer, it, right }
      end
    end
  end

  # Where one of two allow lines names somebody else too, what it says is said of that one as well, so the name that
  # stands twice goes on a line of its own. What the message says is done here to the letter: the clerk then keeps every
  # reason and every name of both lines, and whoever else they name keeps what their own line said, and no more.
  def test_a_name_that_stands_twice_next_to_others_goes_on_a_line_of_its_own
    act = lambda do |*lines|
      "#{SHOP}actor :guest, \"a guest\"\nactor :host, \"a host\"\naction :x, \"x\", on: :sale do\n" \
        "#{lines.map { |who, reason, about| "  allow #{who.map(&:inspect).join(", ")}, if: :open" \
                                            "#{", because: #{reason.inspect}" if reason}" \
                                            "#{", about: #{about.inspect}" if about.any?}\n" }.join}end\n"
    end
    gate  = "; only if they belong to :till: they are :clerk"
    row   = ->(answer, who) { answer.lines.grep(/\A  :#{who} /).map { it[/:open(?:#{gate})?(.*?)   \(/, 1] } }
    both  = "the names of both in one about:, each once"
    lists = [[%i[clerk], %i[clerk guest]], [%i[clerk guest], %i[clerk]], [%i[guest clerk], %i[clerk host]]]
    says  = [nil, "a", "b"].product([[], [:sale], [:till], [:sale, :till], [:till, :sale]])
    lists.product(says, says) do |(ones, others), one, other|
      found = mistakes(act.([ones, *one], [others, *other]))
      assert_equal 1, found.size
      advice = found.first[/Write .*/]
      reasons, abouts = [one[0], other[0]].compact.uniq, (one[1] | other[1])
      if [nil, one[0]].include?(other[0]) && (other[1] - one[1]).empty?
        assert_equal "Write each name once", advice, "nothing would be lost"
        next assert loads(act.(*[[ones, *one], [others - %i[clerk], *other]].reject { it.first.empty? }))
      end

      assert advice.start_with?("Write :clerk once, on a line of its own under the same conditions, with "), advice
      reason = if advice.include?("both reasons in one because:") then reasons.join(", and ")
               elsif advice.include?("its reason") then reasons.fetch(0).tap { assert_equal 1, reasons.size }
               end
      names = if advice.end_with?(both) then abouts
              elsif advice.end_with?("its about:") then [one[1], other[1]].max_by(&:size)
              else []
              end
      lines = [[ones - %i[clerk], *one], [%i[clerk], reason, names], [others - %i[clerk], *other]]
      answer = loads(act.(*lines.reject { it.first.empty? })).who(:x)
      said = lambda do |why, about|
        "#{"; because #{why}" if why}#{"; about #{about.map(&:inspect).join(", ")}" if about.any?}"
      end
      assert_equal [reasons, abouts.sort], [reason.to_s.split(", and "), names.sort], advice
      assert_equal [said.(reason, names)], row.(answer, :clerk), advice
      { ones => one, others => other }.each do |who, its|
        (who - %i[clerk]).each { assert_equal [said.(*its)], row.(answer, it), advice }
      end
    end

    # Of two names that stand twice each is said, and each has its line.
    found = mistakes(act.([%i[clerk guest], nil, [:sale]], [%i[guest clerk host], "b", []]))
    assert_equal [":guest", ":clerk"].map { "Write #{it} once, on a line of its own under the same conditions, with " \
                                            "its reason and its about:" }, found.map { it[/Write .*/] }
    assert loads(act.([%i[guest], "b", [:sale]], [%i[clerk], "b", [:sale]], [%i[host], "b", []]))
  end

  # A never line twice in one action. On another action it is another statement.
  def test_a_never_line_twice_with_the_same_conditions_is_refused
    act  = lambda do |*lines|
      "#{SHOP}action :x, \"x\", on: :sale, by: :clerk do\n#{lines.map { "  never #{it}\n" }.join}end\n"
    end
    said = "s.rb:13: never stands twice with the same conditions (s.rb:12); only one of them would count. " \
           "Write each never once"
    [["if: :open", "if: :open"], ["if: \"x\"", "if: [\"x\"], because: \"so\""], ["unless: :open", "unless: :open"],
     ["if: [:open, \"x\"]", "if: [\"x\", :open], about: :sell"],
     ["if: \"x\", unless: :open", "unless: :open, if: \"x\""]].each do |lines|
      more = ", with its reason" if lines.last.include?("because:")
      more = ", with its about:" if lines.last.include?("about:")
      assert_equal ["#{said}#{more}"], mistakes(act.(*lines)), lines.inspect
    end
    [["if: :open", "unless: :open"], ["if: :open", "if: :closed"], ["if: :open", "if: [:open, \"x\"]"]].each do |lines|
      assert loads(act.(*lines)), lines.inspect
    end
    assert loads("#{act.("if: \"x\"")}action :y, \"y\", on: :sale, by: :clerk do\n  never if: \"x\"\nend\n")
    assert_equal 2, mistakes(act.("if: :opne", "if: :opne")).size, "a condition that is refused is not said to repeat"
    three = mistakes(act.("if: \"x\"", "if: \"x\"", "if: \"x\""))
    assert_equal [said, said.sub("s.rb:13", "s.rb:14")], three
  end

  # An example gives its inputs by name, so a formula that takes one by its position would get all of them as one hash.
  def test_a_formula_takes_its_inputs_by_name
    said = "s.rb:12: formula takes its inputs by name, as an example gives them: ->(a:, b:) { … }"
    ["->(a) { a }", "->(a, b:) { b }", "->(a = 1) { a }", "->(*all) { all }", "proc { |a| a }", "->(_) { 1 }", "-> { it }", "-> { _1 }"].each do |written|
      assert_equal [said], mistakes("#{SHOP}rule :x, \"x\" do\n  formula #{written}\n  example a: 1, gives: 1\nend\n"), written
    end
    ["->(a:) { a }", "->(a: 2) { a }", "->(**all) { all[:a] }"].each do |written|
      assert loads("#{SHOP}rule :x, \"x\" do\n  formula #{written}\n  example a: 1, gives: 1\nend\n"), written
    end
    assert loads("#{SHOP}rule :x, \"x\" do\n  formula -> { 1 }\n  example gives: 1\nend\n")
  end

  # A decimal fraction is not exact wherever it stands in an example: at the top, in a list, a hash or a range.
  def test_a_decimal_fraction_deep_in_an_example_is_refused
    ["0.5", "[1, 0.5]", "{ net: [0.5] }", "0.5..1", "{ 0.5 => 1 }"].each do |written|
      assert_equal ["s.rb:13: a: decimal fraction; write exact numbers, for example 0.23r"],
                   mistakes("#{SHOP}rule :x, \"x\" do\n  formula ->(a:) { 1 }\n  example a: #{written}, gives: 1\nend\n"), written
    end
    assert_equal ["s.rb:13: gives: decimal fraction; write exact numbers, for example 0.23r"],
                 mistakes("#{SHOP}rule :x, \"x\" do\n  formula ->(a:) { [1] }\n  example a: 1, gives: [1.0]\nend\n")
    assert loads("#{SHOP}rule :x, \"x\" do\n  formula ->(a:) { 1 }\n  example a: [0.5r, { net: 2 }].then { it << it }, gives: 1\nend\n")
  end

  # A method called on a value is no misspelt word: the error says what was called on what.
  def test_a_method_called_on_a_value_is_named_as_one
    { 'define :x, "a".nope' => ['"a"', "nope"], 'define :x, "x", in: :sale.nope(1)' => [":sale", "nope"], "limit :x, \"x\", 5.nope, :days" => %w[5 nope],
      'question nil.define' => %w[nil define], 'question [1, "b"].puts("x")' => ['[1, "b"]', "puts"] }.each do |statement, (value, name)|
      assert_equal ["s.rb:11: #{name} is called on #{value}, which does not take it; a statement is made of " \
                    "names, sentences and numbers as they are"], mistakes("#{SHOP}#{statement}\n"), statement
    end
    { "nope :x, \"x\"" => "there is no word nope.", "define :x, nope" => "there is no word nope.", "define :x, nope(1)" => "there is no word nope.",
      "define :x, \"x\" do\n  flg :y, \"y\"\nend" => "there is no word flg. Did you mean flag?", "define :x, Nope" => "there is no word Nope." }.each do |statement, said|
      assert_match(/\As\.rb:1[12]: #{Regexp.escape(said)}\z/, mistakes("#{SHOP}#{statement}\n").first, statement)
    end
  end

  # A method that a value does take, called wrongly, is no statement with a word missing.
  def test_a_method_called_wrongly_is_not_a_word_that_misses_a_name
    { 'define :x, "a".center' => "center (wrong number of arguments (given 0, expected 1..2))",
      'limit :x, "x", 5.round(1, 2, 3), :days' => "round (wrong number of arguments (given 3, expected 0..1))",
      'limit :x, "x", Integer("many"), :days' => 'Integer (invalid value for Integer(): "many")' }.each do |statement, said|
      method, why = said.split(" ", 2)
      assert_equal ["s.rb:11: Ruby's #{method} cannot be called so #{why}; a statement is made of names, sentences and " \
                    "numbers as they are"], mistakes("#{SHOP}#{statement}\n"), statement
    end
    assert_equal ["s.rb:11: this line cannot be read as a statement of a spec (ArgumentError: x)"],
                 mistakes("#{SHOP}define :x, (raise ArgumentError, \"x\")\n")
    missing = "a name, a sentence or a number is missing, or there is something extra (wrong number of arguments (given"
    ["define :x", "define :x, \"x\", 5", "limit :x, \"x\", 5", "rule :x, \"x\" do\n  formula\nend"].each do |statement|
      assert_match(/\As\.rb:1[12]: #{Regexp.escape(missing)}/, mistakes("#{SHOP}#{statement}\n").first, statement)
    end
  end

  # How much is a number from zero up; a period is one too.
  def test_a_limit_is_not_below_zero
    limit = ->(more) { "#{SHOP}limit :x, \"x\", #{more}\n" }
    { "-1, :attempts" => "limit needs a number that is not below zero, not -1", "Float::NAN, :days" => "limit needs a number, not NaN",
      "-1/2r, :days" => "limit needs a number that is not below zero, not -0.5r", '"5", :days' => 'limit needs a number, not "5"',
      "Float::INFINITY, :days" => "limit needs a number, not Infinity", "-Float::INFINITY, :days" => "limit needs a number, not -Infinity",
      **["-3", "0", "0.0", "Float::INFINITY", "Float::NAN"].to_h do |much|
        ["5, :attempts, per: [#{much}, :minutes]", "per: takes [number above zero, unit of time], not [#{much.sub("Float::INFINITY", "Infinity").sub("Float::NAN", "NaN")}, :minutes]."]
      end }.each do |more, said|
      assert_equal ["s.rb:11: #{said}"], mistakes(limit.(more)), more
    end
    assert_match(/\As.rb:12: states lists at least two/, mistakes("#{SHOP}define :box, \"a box\" do\n  states \"look\", \"its look\", :a, :b\nend\n").first)
    ["0, :attempts", "1/2r, :hours", "3, :attempts, per: [1, :days]"].each { assert loads(limit.(it)), it }
  end

  # An input of an example and what it gives are free, so such a value may stand there; the one mistake is a result
  # that differs, or that the formula cannot give.
  def test_an_example_that_holds_itself_is_compared_like_any_other
    rule = "rule :same, \"it is what it was\" do\n  formula ->(a:) { %s }\n  example a: %s, gives: %s\nend\n"
    at   = "s.rb:#{SHOP.lines.size + 3}: the formula of :same"
    { ["a", "[1].tap { it << it }", "1"] => "gives [1, [...]], but the example says 1",
      ["1", "1", "[1].tap { it << it }"] => "gives 1, but the example says [1, [...]]",
      ["exit", "1", "1"] => "could not calculate this example (SystemExit: exit)",
      ["raise(NotImplementedError)", "1", "1"] => "could not calculate this example (NotImplementedError)",
      ["b = ->(c) { b.(c) + 1 }; b.(1)", "1", "1"] => "could not calculate this example (SystemStackError: stack level too deep)"
    }.each { |written, said| assert_equal ["#{at} #{said}"], mistakes(SHOP + format(rule, *written)), written }
  end

  # Whatever the Ruby in a formula or in a block raises, also what a program does not commonly rescue, is one error at
  # its line. A signal ends the loading there: whoever stops the tool does not wait for the next example.
  def test_whatever_ruby_raises_is_one_error_at_its_line
    odd = "Class.new(Exception) { def message = raise(Exception, \"no\") }"
    { 'raise Exception, "x"' => "Exception: x", "raise Class.new(Exception), \"x\\ny\"" => "#<Class>: x",
      "raise #{odd}" => "#<Class>",
      "raise SystemExit" => "SystemExit", "raise SecurityError, \"a\\xFF\"" => "SecurityError: a\u{FFFD}" }.each do |written, said|
      rule = "rule :x, \"x\" do\n  formula ->(a:) { #{written} }\n  example a: 1, gives: 1\nend\n"
      assert_equal ["s.rb:13: the formula of :x could not calculate this example (#{said})"], mistakes(SHOP + rule),
                   written
      assert_equal ["s.rb:12: this line cannot be read as a statement of a spec (#{said})"],
                   mistakes("#{SHOP}scenario :x, :clerk, \"x\" do\n  #{written}\nend\n"), written
    end
    silent = "raise Class.new(ArgumentError) { def message = raise }"
    assert_equal ["s.rb:13: the formula of :x could not calculate this example (#<Class>)"],
                 mistakes("#{SHOP}rule :x, \"x\" do\n  formula ->(a:) { #{silent} }\n  example a: 1, gives: 1\nend\n")
    assert_match(/\As\.rb:12: .*#<Class>/, mistakes("#{SHOP}scenario :x, :clerk, \"x\" do\n  #{silent}\nend\n").first)
  end

  # A signal is whoever runs the tool, stopping it, and memory that has run out is the machine's: neither is said of
  # a line of the spec, also when it comes while an error of the spec's own is asked for its message.
  def test_a_signal_is_no_mistake_in_the_spec
    { "raise Interrupt, \"\"" => Interrupt, "raise SignalException, \"TERM\"" => SignalException,
      "raise NoMemoryError" => NoMemoryError,
      "raise NoMemoryError, \"x\", []" => NoMemoryError, "raise NoMemoryError.new(\"x\").freeze" => NoMemoryError,
      "raise Class.new(StandardError) { def message = raise(Interrupt, \"\") }" => Interrupt }.each do |written, raised|
      ["rule :x, \"x\" do\n  formula ->(a:) { #{written} }\n  example a: 1, gives: 1\nend\n",
       "scenario :x, :clerk, \"x\" do\n  #{written}\nend\n", "define :x, (#{written})\n"].each do |statement|
        Dir.mktmpdir("vademecum-signal") do |dir|
          file = File.join(dir, "s.rb").tap { File.write(it, SHOP + statement) }
          assert_equal raised, assert_raises(raised) { Vademecum.load(file) }.class, statement
        end
      end
    end
  end

  # That a formula does not take its inputs is said of the inputs alone: an error of the same class raised inside it is
  # one of the calculation.
  def test_only_inputs_a_formula_does_not_take_are_said_to_be_so
    of = ->(formula, given) { mistakes("#{SHOP}rule :x, \"x\" do\n  formula #{formula}\n  example #{given}gives: 1\nend\n") }
    { ["->(a:) { a }", "b: 1, "] => "missing keyword: :a", ["->(a:) { a }", "a: 1, b: 1, "] => "unknown keyword: :b",
      ["->(a:) { a }", ""] => "missing keyword: :a", ["->(a: 1) { a }", "b: 1, "] => "unknown keyword: :b",
      ["-> { 1 }", "a: 1, "] => "wrong number of arguments (given 1, expected 0)" }.each do |given, why|
      assert_equal ["s.rb:13: the formula of :x does not take these inputs: #{why}"], of.(*given), given.inspect
    end
    { ["->(a:) { Integer(a) }", "a: \"b\", "] => 'ArgumentError: invalid value for Integer(): "b"',
      ["->(a:) { a.round(1, 2, 3) }", "a: 1, "] => "ArgumentError: wrong number of arguments (given 3, expected 0..1)",
      ["->(a:) { ->(b:) { b }.call }", "a: 1, "] => "ArgumentError: missing keyword: :b",
      ["->(a:) { throw a }", "a: :b, "] => "UncaughtThrowError: uncaught throw :b",
      ["->(**all) { raise ArgumentError, \"no\" }", "a: 1, "] => "ArgumentError: no",
      ["->(a: Integer(\"b\")) { a }", ""] => 'ArgumentError: invalid value for Integer(): "b"' }.each do |given, why|
      assert_equal ["s.rb:13: the formula of :x could not calculate this example (#{why})"], of.(*given), given.inspect
    end
  end

  # Text that is not UTF-8 is refused where it is said, a free value included: a drawing would end on it with a backtrace.
  def test_a_text_that_is_not_utf_8_is_refused_at_its_line
    foreign = { '"a\xFFb"' => '"a\xFFb"', '"\xC5\xBC".b' => '"\xC5\xBC"', '"ż".encode("ISO-8859-2")' => '"\xBF"',
                '"ż".encode("ISO-8859-2").to_sym' => ':"\xBF"' }
    places  = { **PLACES, "source" => ['rule :x, "x", source: %s', 1], "default" => ['setting :x, "x", default: { a: [%s] }', 1],
                "a" => ["rule :x, \"x\" do\n  formula ->(a:) { 1 }\n  example a: %s, gives: 1\nend", 3],
                "define" => ['define :x, %s', 1] }
    places.each do |option, (statement, line)|
      foreign.each do |written, shown|
        assert_equal ["s.rb:#{SHOP.lines.size + line}: #{option}: holds #{shown}, which is no text in UTF-8; names and " \
                      "sentences are written in UTF-8"], mistakes("#{SHOP}#{format(statement, written)}\n"), statement
      end
    end
    ['"abc".b', '"abc".encode("ISO-8859-2")', '"żółć"'].each { assert loads(%(#{SHOP}define :x, #{it}\n)), it }
    # Also when only the key of a value is such a text.
    assert_match(/\As\.rb:12: kinds: holds /, mistakes(%(#{SHOP}define :x, "x" do\n  kinds :a, "ż".encode("ISO-8859-2").to_sym => "b"\nend\n)).first)
    assert_match(/\As\.rb:13: example: holds /, mistakes(%(#{SHOP}rule :x, "x" do\n  formula ->(**) { 1 }\n) +
                                                         %(  example "ż".encode("ISO-8859-2").to_sym => 1, gives: 1\nend\n)).first)
  end

  # A file is UTF-8 whole, whatever a comment at its top or a comment within says, and no file runs before all are read.
  def test_a_file_that_is_not_utf_8_is_refused_at_its_line
    said = "this file is not text in UTF-8; write it again in UTF-8"
    { "#{SHOP}# a caf\xE9\n" => 11, "# encoding: iso-8859-2\nproduct :s, \"\xB1\"\n" => 2, "product :s, \"\xFF\"\n" => 1 }.each do |text, line|
      assert_equal ["s.rb:#{line}: #{said}"], mistakes(text)
    end
    assert_equal ["s.rb:2: product: holds \"\\xC5\\xBC\", which is no text in UTF-8; names and sentences are written in UTF-8"],
                 mistakes("# encoding: iso-8859-2\nproduct :s, \"ż\"\n")
  end

  # On kinds and states every key but because: and about: is a value, so a misspelt one would become a value. The rule
  # is the owner's: one edit away from because, or about with two neighbouring letters swapped.
  def test_what_counts_as_a_misspelt_reason
    slips = { because: %w[ecause bcause beause becuse becase becaue becaus   abecause bbecause beecause becausse becauses
                          because_ xecause bacause becouse becausd   ebcause bceause beacuse becuase becasue becaues],
              about: %w[baout aobut abuot abotu] }
    slips.each { |option, keys| keys.each { assert_equal option, Vademecum.slip(it.to_sym), it } }
    values = %w[because about   abot abort bout abou aboutt bbout abouts About cause becuas becaesu ebcuase becauseof
                besause_ paid draft b x a]
    values.each { assert_nil Vademecum.slip(it.to_sym), it }
  end

  def test_a_misspelt_reason_is_refused_in_every_form_and_every_other_key_is_a_value
    forms = { "kinds" => ["kinds :a, :b, %s", 'kinds a: "one", b: "two", %s', "kinds :a, %s", 'kinds %s, a: "one", b: "two"'],
              "states" => ["states :a, :b, %s", 'states a: "one", b: "two", %s', 'states :x, "a feature", :a, :b, %s',
                           'states :x, "a feature", a: "one", b: "two", %s'] }
    thing = ->(line) { "#{SHOP}define :box, \"a box\" do\n  #{line}\nend\n" }
    said  = "s.rb:#{SHOP.lines.size + 2}: %s does not take %s:. Did you mean %s:? It takes: because:, about:, and " \
            "values, but none of this name, so that a misspelt reason never becomes a value"
    forms.each do |word, lines|
      lines.each do |line|
        { becuase: :because, abuot: :about }.each do |key, meant|
          assert_equal [format(said, word, key, meant)], mistakes(thing.(format(line, "#{key}: \"why\""))), line
        end
        %w[abot abort bout].each { assert loads(thing.(format(line, "#{it}: \"a name\""))).locals(it.to_sym).any?, line }
      end
    end
    assert loads(thing.("states :becuase, :draft")).locals(:becuase).any?, "a name written by its position is a name"
  end

  # What an example says besides the inputs never reaches the formula: a default would be used without a word.
  def test_an_input_is_not_called_as_what_an_example_says_besides
    rule = "rule :x, \"x\" do\n  formula %s\n  example a: 1, %s: \"why\", gives: 1\nend\n"
    %w[because about].each do |name|
      said = "s.rb:12: formula: #{name}: cannot be an input: on an example #{name}: is an option, so the formula would " \
             "never get it"
      ["->(a:, #{name}:) { a }", "->(a:, #{name}: 2) { a }", "proc { |a:, #{name}: 2| a }"].each do |formula|
        assert_equal [said], mistakes(SHOP + format(rule, formula, name).sub('about: "why"', "about: :sale")), formula
      end
    end
    assert_equal ["s.rb:12: formula: gives: cannot be an input: on an example gives: is the result, so the formula " \
                  "would never get it"], mistakes("#{SHOP}rule :x, \"x\" do\n  formula ->(a:, gives: 2) { a }\n  example a: 1, gives: 1\nend\n")
    words = File.read(File.join(__dir__, "..", "docs", "words.md"), encoding: Encoding::UTF_8)
    assert_includes words, "On an `example` such a misspelling is refused too, and every key other than `gives:`, `because:` and `about:` is an input."
    assert loads(%(#{SHOP}rule :x, "x" do\n  formula ->(**all) { all.size }\n  example a: 1, b: 2, gives: 2, because: "so", about: :sale\nend\n))
    # Any other name is an input, also one that a rule of kinds or states takes for no slip.
    assert loads(%(#{SHOP}rule :x, "x" do\n  formula ->(**all) { all.size }\n  example abort: 1, bout: 2, gives: 2\nend\n))
    assert_equal ["s.rb:13: example does not take abuot:. Did you mean about:? It takes: gives:, because:, about:, and " \
                  "inputs, but none of this name, so that a misspelt reason never becomes an input"],
                 mistakes(%(#{SHOP}rule :x, "x" do\n  formula ->(**all) { all.size }\n  example abuot: 1, gives: 1\nend\n))
  end

  # Two formulas in one rule: which of them an example is of, nobody can tell, so only the second one is said.
  def test_a_second_formula_is_the_only_mistake_said
    more = %(rule :x, "x" do\n  formula ->(a:) { a }\n  formula ->(a:) { 2 * a }\n  example a: 1, gives: 2\nend\n)
    assert_equal ["s.rb:13: formula stands once in a rule (s.rb:12); a second way to calculate is another rule"],
                 mistakes(SHOP + more)
    assert loads(SHOP + more.sub("  formula ->(a:) { a }\n", ""))
    words = File.read(File.join(__dir__, "..", "docs", "words.md"), encoding: Encoding::UTF_8)
    assert_includes words, "gives: 3` | `rule`; `formula` once |"
  end

  # One effect does not set and clear one flag. A list in to: is a choice, and one in sets: and clears: all its flags.
  def test_an_effect_does_not_contradict_itself
    box  = %(define :box, "a box" do\n  states :shut, :open, :gone\n  states :look, "its look", :plain, :gilt\n) +
           %(  flag :full, "full"\n  flag :late, "late"\nend\naction :x, "x", on: :box, by: :clerk do\n  effect "y", changes: :box, %s\nend\n)
    said = ->(more) { mistakes(SHOP + format(box, more)) }
    assert_equal ["s.rb:18: sets: and clears: both name :full; one effect either sets a flag or clears it"],
                 said.("sets: [:full, :late], clears: :full")
    assert_equal ["s.rb:18: :gon is not a state or a value of a feature in :box. Did you mean :gone?"], said.("to: [:open, :gon]")
    # A choice is between things of one sort: states of the life, or values of one feature.
    one = "; a list there is a choice, so it names states of the life, or values of one feature; where both follow, " \
          "write one effect for each"
    { "to: [:open, :gilt]" => ":open is a state of the life, and :gilt is a value of :look",
      "to: [:gilt, :gone, :plain, :open]" => ":gilt and :plain are values of :look, and :gone and :open are states of the life",
      "to: [:gilt, :near]" => ":gilt is a value of :look, and :near is a value of :reach" }.each do |more, what|
      assert_equal ["s.rb:19: to: #{what}#{one}"],
                   mistakes(SHOP + format(box.sub("  flag :full", "  states :reach, \"how far\", :near, :far\n\\0"), more))
    end
    # Done to the letter it loads, the story says that both follow, and the data where each leads.
    both = "  effect \"it is opened\", changes: :box, to: :open\n  effect \"it is gilded\", changes: :box, to: :gilt\nend\n" \
           "scenario :day, :clerk, \"a day\" do\n  step :clerk, :x\nend\n"
    book = Dir.mktmpdir("vademecum-both") do |dir|
      text = "#{SHOP}define :box, \"a box\" do\n  states :open, :gone\n  states :look, \"its look\", :plain, :gilt\nend\n" \
             "action :x, \"x\", on: :box, by: :clerk do\n#{both}"
      Vademecum.load(File.join(dir, "s.rb").tap { File.write(it, text) })
    end
    assert_match(/then: it is opened\n +then: it is gilded$/, book.scenario(:day))
    assert_equal [["open"], ["gilt"]], JSON.parse(book.data)["actions"].last["effects"].map { it["to"] }
    ["sets: :full, clears: :late", "to: :open", "to: [:open, :gone]", "to: [:gilt, :plain]",
     "to: :gilt, sets: [:full, :late]"].each do |fine|
      assert loads(SHOP + format(box, fine)), fine
    end
    assert loads(SHOP + %(action :x, "x", changes: :sale, to: [:open, :closed], by: :clerk\n)), "a header words it as a choice"
  end

  # A value under if: or unless: that is none of the forms of the vocabulary would be taken for a condition whose names
  # nobody looked at. Each is refused at its line, on every word that takes conditions.
  def test_a_condition_without_a_form_is_refused_on_every_word
    lines = { 1 => 'action :x, "x", on: :sale, by: :clerk, %s', 2 => ["action :x, \"x\", on: :sale do\n  allow :clerk, %s\nend",
              "action :x, \"x\", on: :sale, by: :clerk do\n  never %s\nend",
              "action :x, \"x\", on: :sale, by: :clerk do\n  effect \"y\", %s\nend"],
              3 => "define :x, \"x\" do\n  states :a, :b\n  starts_as :b, %s\nend" }
    odd = { "nil" => nil, "{}" => nil, "[]" => nil, "[{}]" => "{}", "{ [:sale, :till] => :nope }" => "{[:sale, :till] => :nope}",
            "{ [:sale] => :open }" => "{[:sale] => :open}", "{ [] => :open }" => "{[] => :open}",
            "{ nil => :open }" => "{nil => :open}", "{ sale: nil }" => "{sale: nil}", "{ sale: [] }" => "{sale: []}",
            "[:credit, { sale: :open, till: nil }]" => "{till: nil}" }
    fine = [":credit", '"it rains"', "[:credit, \"it rains\"]", "{ sale: :open }", "{ sale: [:open, :closed] }",
            "{ sale: :open, clerk: :tired }"]
    shop = "#{SHOP}setting :credit, \"pay later\"\n".sub('"somebody who sells"', "\\0 do\n  flag :tired, \"tired\"\nend")
    lines.each do |line, statements|
      [*statements].product(%w[if unless]).each do |statement, option|
        odd.each do |written, shown|
          assert_equal ["s.rb:#{shop.lines.size + line}: #{option}: #{shown || written} is no condition. #{option}: takes " \
                        "a name, { thing: :name }, a sentence, or a list of those"],
                       mistakes(shop + format(statement, "#{option}: #{written}")), statement
        end
        fine.each { assert loads(shop + format(statement, "#{option}: #{it}")), statement }
      end
    end
  end

  # A list of conditions means all of them at once, and a thing is of one kind, in one state of its life and has one
  # value of a feature at a time; and what unless: takes away whenever if: holds is never there.
  def test_a_condition_that_can_never_hold_is_refused
    box = <<~'SPEC'
      define :box, "a box", of: :clerk do
        kinds :small, :big
        states :shut, :open, :gone
        states :look, "its look", :plain, :gilt
        states :use, "its use", :own_use, :gift
        flag :late, "late"
        flag :full, "full"
      end
      setting :rainy, "it rains"
    SPEC
    state, kind = ":box is in one of its states at a time", ":box is of one of its kinds at a time"
    both = ->(what) { "if: and unless: both say #{what}, so this can never hold" }
    never = { "if: [:open, :shut]" => "if: :open and :shut can never hold at once: #{state}",
              "if: [:late, :big, \"x\", :small]" => "if: :big and :small can never hold at once: #{kind}",
              "if: [:plain, :gilt]" => "if: :plain and :gilt can never hold at once: :box has one value of :look at a time",
              "if: [:open, :shut, :gone]" => "if: :open, :shut and :gone can never hold at once: #{state}",
              "unless: [:open, :shut]" => "unless: :open and :shut can never hold at once: #{state}",
              "if: :late, unless: :late" => both.(":late"), "if: [:late, :open], unless: :open" => both.(":open"),
              "if: [:late, :open], unless: [:open, :late]" => both.(":open and :late"),
              "if: :rainy, unless: :rainy" => both.(":rainy"), "if: \"x\", unless: \"x\"" => both.('"x"'),
              "if: :own, unless: :own" => both.(":own") }
    fine  = ["if: [:open, :big, :gilt, :gift, :late, :full, :rainy, :own]", "if: [:open, { box: :shut }]",
             "if: { box: [:open, :shut] }", "if: [{ sale: :open }, :shut]", "if: :late, unless: [:late, :full]",
             "if: :open, unless: :big", "if: :open, unless: { sale: :open }", "if: :open, unless: { box: :open }",
             "if: [:late, :full]"]
    # What to write for one or the other, by the statement and its option; none where no such way is.
    enough, left = "; if one of them is enough, write one ", "with if: in place of unless: for the other state: :gone"
    lines = { 'action :x, "x", on: :box, by: :clerk, %s' =>
                [20, { "if" => "#{enough}allow for each in the block, in place of by:",
                       "unless" => "#{enough}never if: for each in the block" }],
              "action :x, \"x\", on: :box do\n  allow :clerk, %s\nend" => [21, { "if" => "#{enough}allow for each", "unless" => "#{enough}allow #{left}" }],
              "action :x, \"x\", on: :box, by: :clerk do\n  never %s\nend" => [21, { "if" => "#{enough}never for each", "unless" => "#{enough}never #{left}" }],
              "action :x, \"x\", on: :box, by: :clerk do\n  effect \"y\", %s\nend" =>
                [21, { "if" => "#{enough}effect for each", "unless" => "#{enough}effect #{left}" }] }
    lines.each do |statement, (at, advice)|
      never.each do |held, said|
        more = advice[held[/\A\w+/]] if said.include?("at once")
        assert_equal ["s.rb:#{at}: #{said}#{more}"], mistakes("#{SHOP}#{box}#{format(statement, held)}\n"), held
      end
      fine.each { |held| assert loads("#{SHOP}#{box}#{format(statement, held)}\n"), held }
    end
    step = "action :x, \"x\", on: :box, by: :clerk\nscenario :y, :clerk, \"y\" do\n  step :clerk, :x, if: [:open, :shut]\nend\n"
    assert_equal ["s.rb:22: #{never["if: [:open, :shut]"]}"], mistakes(SHOP + box + step)
    start = box.sub("  flag :late", "  starts_as :gilt, if: [:open, :shut]\n  flag :late")
    assert_equal ["s.rb:16: #{never["if: [:open, :shut]"]}#{enough}starts_as for each"], mistakes(SHOP + start)
    assert_equal ["s.rb:16: #{never["unless: [:open, :shut]"]}#{enough}starts_as #{left}"], mistakes(SHOP + start.sub("if:", "unless:"))
    # The line that lists the values is itself refused: nobody can tell which of them go together.
    broken = "define :jar, \"a jar\" do\n  states :look, 5, :plain, :gilt\nend\naction :x, \"x\", on: :jar, by: :clerk, if: [:look, :plain]\n"
    assert_equal 1, mistakes(SHOP + broken).size
  end

  # The advice of that refusal is done to the letter: the spec loads, and the answer says one or the other.
  def test_what_is_advised_for_one_or_the_other_says_so
    spec = lambda do |statement, starts = nil|
      text = "#{SHOP}define :box, \"a box\" do\n  states :shut, :open, :gone\n  states :look, \"its look\", :plain, :gilt\n" \
             "#{starts}end\ndefine :bag, \"a bag\" do\n  one :box\nend\n#{statement}\nscenario :day, :clerk, \"a day\" do\n  step :clerk, :x\nend\n"
      Dir.mktmpdir("vademecum-advice") { |dir| Vademecum.load(File.join(dir, "s.rb").tap { File.write(it, text) }) }
    end
    head, block = "action :x, \"x\", on: :box, by: :clerk", "do\n  %s\nend"
    shut, open = ":box is :shut", ":box is :open"
    { "#{head}, if: [:shut, :open]" =>
        ["allow for each in the block, in place of by:",
         "action :x, \"x\", on: :box #{format(block, "allow :clerk, if: :shut\n  allow :clerk, if: :open")}",
         [/^  :clerk  if #{shut} /, /^  :clerk  if #{open} /]],
      "#{head}, unless: [:shut, :open]" =>
        ["never if: for each in the block", "#{head} #{format(block, "never if: :shut\n  never if: :open")}",
         [/^  :clerk  no conditions /, /^  never  if #{shut} /, /^  never  if #{open} /]],
      "action :x, \"x\", on: :box #{format(block, "allow :clerk, if: [:shut, :open]")}" =>
        ["allow for each", "action :x, \"x\", on: :box #{format(block, "allow :clerk, if: :shut\n  allow :clerk, if: :open")}",
         [/^  :clerk  if #{shut} /, /^  :clerk  if #{open} /]],
      "#{head} #{format(block, "never if: [:shut, :open]")}" =>
        ["never for each", "#{head} #{format(block, "never if: :shut\n  never if: :open")}",
         [/^  never  if #{shut} /, /^  never  if #{open} /]],
      "#{head} #{format(block, "effect \"y\", if: [:shut, :open]")}" =>
        ["effect for each", "#{head} #{format(block, "effect \"y\", if: :shut\n  effect \"y\", if: :open")}",
         [/then: y \(if #{shut}\)/, /then: y \(if #{open}\)/]] }.each do |wrong, (advice, right, said)|
      error = assert_raises(Vademecum::Error) { spec.(wrong) }
      assert error.message.end_with?("; if one of them is enough, write one #{advice}"), error.message
      book = spec.(right)
      said.each { assert_match it, "#{book.who(:x)}\n#{book.scenario(:day)}", advice }
    end
    twice = "  starts_as :gilt, if: :shut\n  starts_as :gilt, if: :open\n"
    assert_match(/^Starts as: .*:gilt \(if #{shut}\); :gilt \(if #{open}\)/, spec.(head, twice).about(:box))

    words = File.read(File.join(__dir__, "..", "docs", "words.md"), encoding: Encoding::UTF_8)
    assert_includes words, "| All the conditions at once. `unless:` means “except when”. Two states, two kinds or two " \
                           "values of one feature of one thing can never hold at once, so such a list of them is " \
                           "refused; under `if:`, one or the other is written as one line for each (`allow`, `never`, " \
                           "`effect`, `starts_as`), and for another thing as `{ customer: [:new, :active] }`. Under " \
                           "`unless:`, one or the other is written with `if:`, as one line for each of the other " \
                           "states, kinds or values; in the header of an action, as one `never if: …` for each of the " \
                           "two in its block. |"

    # Another thing, on every statement and under both options: a list in braces is one of them.
    ["#{head}, %s", "action :x, \"x\", on: :box #{format(block, "allow :clerk, %s")}", "#{head} #{format(block, "never %s")}",
     "#{head} #{format(block, "effect \"y\", %s")}"].product(%w[if unless]).each do |statement, option|
      statement = statement.sub("on: :box", "on: :bag")
      error = assert_raises(Vademecum::Error) { spec.(format(statement, "#{option}: [{ box: :shut }, { box: :open }]")) }
      form = error.message[/; if one of them is enough, write (.*)\z/, 1]
      book = spec.(format(statement, "#{option}: #{form}"))
      assert_includes "#{book.who(:x)}\n#{book.scenario(:day)}", "#{option} :box is :shut or :open", statement
    end
  end

  # Where one list asks for more than one such thing, the advice is true for the whole list, or none is given.
  def test_advice_for_one_or_the_other_is_true_for_the_whole_list
    spec = <<~'SPEC'
      define :inv, "an invoice" do
        states :draft, :paid
        kinds :bill, :proforma
      end
      define :cust, "a customer" do
        states :new, :gone
      end
      define :note, "a note" do
        states :open, :closed
        one :inv
        one :cust
      end
    SPEC
    allow = ->(on, held) { "#{SHOP}#{spec}action :x, \"x\", on: :#{on} do\n  allow :clerk, #{held}\nend\n" }
    head  = ->(on, held) { "#{SHOP}#{spec}action :x, \"x\", on: :#{on}, by: :clerk, #{held}\n" }
    told  = ->(text) { mistakes(text).map { it[/; if one of them is enough, write (.*)\z/, 1] } }
    two   = "[{ inv: :draft, cust: :new }, { inv: :paid, cust: :gone }]"

    [allow, head].each { |of| assert_equal [nil, nil], told.(of.(:inv, "if: [:draft, :paid, :bill, :proforma]")), "two pairs" }
    assert_equal [nil, nil], told.(allow.(:note, "if: [:open, :closed, { inv: :draft, cust: :new }, { inv: :paid }]"))
    assert_equal [nil, nil], told.(allow.(:note, "if: [{ inv: :draft, cust: :new }, { inv: :paid }, { cust: :gone }]"))
    assert_equal [nil, nil], told.(allow.(:inv, "if: [:draft, :paid], unless: [:bill, :proforma]")), "of both options"
    both = told.(head.(:inv, "if: [:draft, :paid], unless: [:bill, :proforma]"))
    assert_equal ["one allow for each in the block, in place of by:", "one never if: for each in the block"], both, "each its own"

    # Several names in one { … } hold together, so each { … } has a line of its own; a list in one would hold more.
    assert_equal ["one allow for each"] * 2, told.(allow.(:note, "if: #{two}"))
    assert_equal ["one allow for each in the block, in place of by:"] * 2, told.(head.(:note, "if: #{two}"))
    assert_equal ["one never if: for each in the block"] * 2, told.(head.(:note, "unless: #{two}"))
    assert_equal [nil] * 2, told.(allow.(:note, "unless: #{two}"))
    assert_equal ["one allow for each"], told.(allow.(:note, "if: [{ inv: :draft, cust: :new }, { inv: :paid }]"))
    assert loads("#{SHOP}#{spec}action :x, \"x\", on: :note do\n  allow :clerk, if: { inv: :draft, cust: :new }\n" \
                 "  allow :clerk, if: { inv: :paid, cust: :gone }\nend\n")
    assert loads("#{SHOP}#{spec}action :x, \"x\", on: :note, by: :clerk do\n  never if: { inv: :draft, cust: :new }\n" \
                 "  never if: { inv: :paid, cust: :gone }\nend\n")

    # A pair of the thing itself next to one of another thing: a line for each of the first, with the list in braces.
    assert_equal ["one allow for each", "{inv: [:draft, :paid]}"],
                 told.(allow.(:note, "if: [:open, :closed, { inv: :draft }, { inv: :paid }]"))
    assert loads("#{SHOP}#{spec}action :x, \"x\", on: :note do\n  allow :clerk, if: [:open, { inv: [:draft, :paid] }]\n" \
                 "  allow :clerk, if: [:closed, { inv: [:draft, :paid] }]\nend\n")
    assert_equal ["{inv: [:draft, :paid]}", "{cust: [:new, :gone]}"],
                 told.(allow.(:note, "if: [{ inv: :draft }, { inv: :paid }, { cust: :new }, { cust: :gone }]"))
  end

  # Under unless: outside the header, one or the other is said by what is left: a thing is always in one state of its
  # life, of one kind and has one value of each feature. The advice is done to the letter and the answer says it.
  def test_what_is_advised_under_unless_says_one_or_the_other
    box = "define :box, \"a box\" do\n  states :shut, :open, :gone, :lost\n  states :look, \"its look\", :plain, :gilt, :worn\n" \
          "  kinds :small, :big, :flat\n%send\n"
    day = "scenario :day, :clerk, \"a day\" do\n  step :clerk, :x\nend\n"
    act = ->(line, crud = "on", by = ", by: :clerk") { "action :x, \"x\", #{crud}: :box#{by} do\n#{line}end\n" }
    allow = ->(line, crud = "on") { act.(line, crud, "") }
    told = ->(text, starts = "") { mistakes("#{SHOP}#{format(box, starts)}#{text}#{day}").map { it[/; if one of them is enough, write (.*)\z/, 1] } }
    book = lambda do |text, starts = ""|
      Dir.mktmpdir("vademecum-advice") do |dir|
        Vademecum.load(File.join(dir, "s.rb").tap { File.write(it, SHOP + format(box, starts) + text + day) })
      end
    end
    said = ->(of) { "#{of.who(:x)}\n#{of.scenario(:day)}\n#{of.about(:box)}" }
    states = "with if: in place of unless: for each of the other states: :gone and :lost"

    assert_equal ["one allow #{states}"], told.(allow.("  allow :clerk, unless: [:shut, :open]\n"))
    right = said.(book.(allow.("  allow :clerk, if: :gone\n  allow :clerk, if: :lost\n")))
    [/^  :clerk  if :box is :gone /, /^  :clerk  if :box is :lost /].each { assert_match it, right }

    assert_equal ["one never #{states}"], told.(act.("  never unless: [:shut, :open]\n"))
    right = said.(book.(act.("  never if: :gone\n  never if: :lost\n")))
    [/^  never  if :box is :gone /, /^  never  if :box is :lost /].each { assert_match it, right }

    assert_equal ["one effect #{states}"], told.(act.("  effect \"y\", unless: [:shut, :open]\n"))
    right = said.(book.(act.("  effect \"y\", if: :gone\n  effect \"y\", if: :lost\n")))
    [/then: y \(if :box is :gone\)/, /then: y \(if :box is :lost\)/].each { assert_match it, right }

    plain = act.("")
    assert_equal ["one starts_as #{states}"], told.(plain, "  starts_as :gilt, unless: [:shut, :open]\n")
    right = said.(book.(plain, "  starts_as :gilt, if: :gone\n  starts_as :gilt, if: :lost\n"))
    assert_match(/^Starts as: .*:gilt \(if :box is :gone\); :gilt \(if :box is :lost\)/, right)

    assert_equal ["one allow with if: in place of unless: for the other kind: :flat"], told.(allow.("  allow :clerk, unless: [:small, :big]\n"))
    assert_equal ["one never with if: in place of unless: for the other value of :look: :worn"], told.(act.("  never unless: [:gilt, :plain]\n"))

    # No such way: nothing is left; something else in the list holds together with it; if: names one of the same; or
    # the action creates the thing, of which if: would say that it may start so.
    [allow.("  allow :clerk, unless: [:small, :big, :flat]\n"), allow.("  allow :clerk, unless: [:shut, :open, \"x\"]\n"),
     allow.("  allow :clerk, if: :gone, unless: [:shut, :open]\n"),
     allow.("  allow :clerk, unless: [:shut, :open]\n", "creates")].each { |text| assert_equal [nil], told.(text), text }
    assert_equal [nil], told.(plain, "  starts_as :gilt, unless: [:plain, :worn]\n"), "nor of what it starts as itself"
    assert_equal ["one never #{states}"], told.(act.("  never if: [\"x\", :small], unless: [:shut, :open]\n"))
    assert loads("#{SHOP}#{format(box, "")}#{act.("  never if: [\"x\", :small, :gone]\n  never if: [\"x\", :small, :lost]\n")}")
  end

  # What if: takes is said whole, in the message and in the vocabulary.
  def test_a_value_of_a_feature_is_named_among_what_a_condition_takes
    box = "define :box, \"a box\" do\n  states :look, \"its look\", :plain, :gilt\nend\n"
    act = "action :x, \"x\", on: %s, by: :clerk, if: %s\n"
    [[":box", ":plain"], [":sale", "{ box: :gilt }"]].each { |on, held| assert loads(SHOP + box + format(act, on, held)) }
    assert_equal ["s.rb:14: :plan is not a state, a kind, a value of a feature, a flag or a role in :box, nor a setting, " \
                  "nor the word :creator or :own. Did you mean :plain?"], mistakes(SHOP + box + format(act, ":box", ":plan"))
    words = File.read(File.join(__dir__, "..", "docs", "words.md"), encoding: Encoding::UTF_8)
    assert_includes words, "| `if: :issued` | The thing of this action is in this state, of this kind, has this value " \
                           "of a feature, this flag or this role. "
    assert_includes words, "| `if: { user: :active }` | Another thing is in this state, of this kind, has this value " \
                           "of a feature or this flag. |"
  end

  # Conditions about one other thing hold of that thing together: it has one state of its life, one kind and one value
  # of a feature, as the thing of the action has.
  def test_conditions_on_another_thing_that_can_never_hold_at_once_are_refused
    box = <<~'SPEC'
      define :box, "a box", of: :clerk do
        kinds :small, :big
        states :shut, :open_box, :gone
        states :look, "its look", :plain, :gilt
        flag :late, "late"
      end
      define :jar, "a jar" do
        states :full, :empty
      end
      define :bag, "a bag", in: :jar do
        states :open, :closed
        one :box
      end
    SPEC
    state, kind = ":box is in one of its states at a time", ":box is of one of its kinds at a time"
    never = { "if: [{ box: :shut }, { box: :gone }]" =>
                "if: {box: :shut} and {box: :gone} can never hold at once: #{state}",
              "if: [{ box: :small }, \"x\", { box: :late }, { box: :big }]" =>
                "if: {box: :small} and {box: :big} can never hold at once: #{kind}",
              "if: [{ box: :plain }, { box: :gilt }]" =>
                "if: {box: :plain} and {box: :gilt} can never hold at once: :box has one value of :look at a time",
              "if: [{ box: [:shut, :open_box] }, { box: :gone }]" =>
                "if: {box: [:shut, :open_box]} and {box: :gone} can never hold at once: #{state}",
              "if: [{ box: [:shut, :gone] }, { box: [:shut, :open_box] }, { box: [:gone, :open_box] }]" =>
                "if: {box: [:shut, :gone]}, {box: [:shut, :open_box]} and {box: [:gone, :open_box]} can never hold " \
                "at once: #{state}",
              "if: [{ box: :shut, jar: :full }, { box: :gone }]" =>
                "if: {box: :shut} and {box: :gone} can never hold at once: #{state}",
              "unless: [{ box: :shut }, { box: :gone }]" =>
                "unless: {box: :shut} and {box: :gone} can never hold at once: #{state}",
              "if: { box: :shut }, unless: { box: :shut }" =>
                "if: and unless: both say {box: :shut}, so this can never hold",
              "if: { box: :shut, jar: :full }, unless: { box: :shut }" =>
                "unless: {box: :shut} holds whenever if: does, so this can never hold",
              "if: { box: :shut }, unless: { box: [:shut, :gone] }" =>
                "unless: {box: [:shut, :gone]} holds whenever if: does, so this can never hold",
              "if: [:open, { box: :shut }, { jar: :full }], unless: [{ box: :shut, jar: :full }, :open]" =>
                "unless: {box: :shut, jar: :full} and :open hold whenever if: does, so this can never hold" }
    fine  = ["if: [{ box: :shut }, { jar: :full }]", "if: { box: [:shut, :gone] }",
             "if: [{ box: :shut }, { box: :small }, { box: :gilt }, { box: :late }]",
             "if: [{ box: [:shut, :gone] }, { box: [:gone, :open_box] }]", "if: [{ box: [:shut, :small] }, { box: :gone }]",
             "if: [{ box: [:shut, :late] }, { box: :gone }]",
             "if: { box: [:shut, :gone] }, unless: { box: :shut }", "if: { box: :shut }, unless: { box: :shut, jar: :full }",
             "if: { box: :shut }, unless: [{ box: :shut }, :open]"]
    # One or the other of all that the conditions name, in the order they name it.
    never = never.transform_values do |said|
      next said unless said.include?("at once")

      named = said.scan(/\{box: \[?(.*?)\]?\}/).flatten.flat_map { it.split(", ") }.uniq
      "#{said}; if one of them is enough, write {box: [#{named.join(", ")}]}"
    end
    # Two names in one { … } hold together, so there each { … } has a line of its own.
    held = "if: [{ box: :shut, jar: :full }, { box: :gone }]"
    line = never.delete(held).sub(/write .*\z/, "write one ")
    { "action :x, \"x\", on: :bag, by: :clerk, %s" => 24, "action :x, \"x\", on: :bag do\n  allow :clerk, %s\nend" => 25,
      "action :x, \"x\", on: :bag, by: :clerk do\n  never %s\nend" => 25,
      "action :x, \"x\", on: :bag, by: :clerk do\n  effect \"y\", %s\nend" => 25 }.each do |statement, at|
      never.each { |held, said| assert_equal ["s.rb:#{at}: #{said}"], mistakes("#{SHOP}#{box}#{format(statement, held)}\n"), held }
      fine.each { |held| assert loads("#{SHOP}#{box}#{format(statement, held)}\n"), held }
      word = statement[/^  (\w+) /, 1]&.then { "#{it} for each" } || "allow for each in the block, in place of by:"
      assert_equal ["s.rb:#{at}: #{line}#{word}"], mistakes("#{SHOP}#{box}#{format(statement, held)}\n"), held
    end
    # The line that lists the values, or a value itself, is refused: that alone is said.
    wrong = "action :x, \"x\", on: :bag, by: :clerk, if: [{ box: :shut }, { box: :goone }]\n"
    assert_match(/\As\.rb:24: :goone is not /, mistakes(SHOP + box + wrong).then { |all| all.one? ? all.first : all.inspect })
    broken = box.sub("states :shut", "states 5, :shut")
    assert_equal 1, mistakes("#{SHOP}#{broken}action :x, \"x\", on: :bag, by: :clerk, if: [{ box: :shut }, { box: :gone }]\n").size
  end

  # Two things of one entity may be meant wherever the thing of the action has not exactly one tie to it, and that one
  # to a single thing: then both conditions can hold, and nothing is said.
  def test_conditions_on_two_things_of_one_entity_can_hold
    box  = "define :box, \"a box\" do\n  states :shut, :gone\n%send\n"
    held = ["if: [{ box: :shut }, { box: :gone }]", "if: { box: :shut }, unless: { box: :shut }",
            "if: { box: :shut }, unless: { box: [:shut, :gone] }", "unless: [{ box: :shut }, { box: :gone }]"]
    bag  = ->(ties, home = "", of_box = "") { "#{format(box, of_box)}define :bag, \"a bag\"#{home} do\n  flag :late, \"late\"\n#{ties}end\n" }
    act  = "action :x, \"x\", on: %s, by: :clerk, %s\n"
    { "one" => bag.("  one :box\n"), "one, perhaps none" => bag.("  one :box, optional: true\n"), "in" => bag.("", ", in: :box") }.each do |what, spec|
      held.each { |said| assert_equal 1, mistakes(SHOP + spec + format(act, ":bag", said)).size, "#{what}: #{said}" }
    end
    { "two" => bag.("  one :source, \"it leaves\", is: :box\n  one :target, \"it reaches\", is: :box\n"),
      "many" => bag.("  many :boxes, \"in it\", is: :box\n"), "one and in" => bag.("  one :other, \"another\", is: :box\n", ", in: :box"),
      "one, and one back" => bag.("  one :box\n", "", "  one :spare, \"a spare bag\", is: :bag\n"),
      "only from the other" => bag.("", "", "  many :bags, \"on it\", is: :bag\n"), "none" => bag.("") }.each do |what, spec|
      held.each { |said| assert loads(SHOP + spec + format(act, ":bag", said)), "#{what}: #{said}" }
    end
    held.each { |said| assert loads(SHOP + bag.("") + format(act, ":box", said)), "another box: #{said}" }
    # An actor may be whose the thing is, and also who acts.
    host = "actor :host, \"a host\" do\n  states :shut, :gone\nend\ndefine :hall, \"a hall\", of: :host\n"
    held.each { |said| assert loads(SHOP + host + format(act, ":hall", said.gsub("box", "host"))), said }
  end

  # A word that takes any number of values by position would drop one that is extra or in the wrong place.
  def test_no_value_given_by_position_is_dropped
    step = "scenario :x, :clerk, \"x\" do\n  step %s\nend\n"
    { ':clerk, "looks", :sell' => 'the action stands before the sentence: step :clerk, :sell, "looks"',
      ':clerk, :sell, "sells", "gladly"' =>
        'step takes :who, :action, "sentence" or :who, "sentence", not :clerk, :sell, "sells", "gladly"',
      ':clerk, :sell, :sale'  => 'step takes :who, :action, "sentence" or :who, "sentence", not :clerk, :sell, :sale',
      ":clerk, :sell, 5"      => 'step takes :who, :action, "sentence" or :who, "sentence", not :clerk, :sell, 5',
      ':clerk, :sell, ""'     => 'step takes :who, :action, "sentence" or :who, "sentence", not :clerk, :sell, ""',
      ":clerk, :sell, nil"    => 'step takes :who, :action, "sentence" or :who, "sentence", not :clerk, :sell, nil',
      ':clerk, 5, "looks"'    => 'step takes :who, :action, "sentence" or :who, "sentence", not :clerk, 5, "looks"',
      ':clerk, "looks", "on"' => 'step takes :who, :action, "sentence" or :who, "sentence", not :clerk, "looks", "on"',
      'nil, "looks"'          => 'step takes :who, :action, "sentence" or :who, "sentence", not nil, "looks"'
    }.each { |written, said| assert_equal ["s.rb:12: #{said}"], mistakes(SHOP + format(step, written)), written }
    [":clerk, :sell", ':clerk, :sell, "sells"', ':clerk, "looks"'].each { assert loads(SHOP + format(step, it)), it }

    inside = "action :x, \"x\", on: :sale, by: :clerk do\n  effect %s\nend\n"
    { '"it is done", :sale' => ":sale", '"it is done", "at once"' => '"at once"', '"it is done", 5, nil' => "5, nil",
      '5, "it is done"' => "5" }
      .each do |written, extra|
      said = "s.rb:12: effect takes one sentence and options, not also #{extra}"
      assert_equal [said], mistakes(SHOP + format(inside, written)), written
    end
    Dir.mktmpdir("vademecum-control") do |dir|
      File.write(File.join(dir, "main.rb"), SHOP)
      File.write(File.join(dir, "more.rb"), %(area :more, "more"\neffect :sell, "it is told", :sale\n))
      error = assert_raises(Vademecum::Error) { Vademecum.load(dir) }
      assert_equal "more.rb:2: effect takes one sentence and options, not also :sale", error.message
      File.write(File.join(dir, "more.rb"), %(area :more, "more"\neffect :sell, "it is told"\n))
      assert Vademecum.load(dir)
    end
  end

  # What a check says of one statement it often reads in another. When the other one is itself refused, the check would
  # say of a true statement that it is wrong, so it says nothing: the refused one is the only mistake said.
  def test_a_refused_statement_is_the_only_mistake_said
    refused = lambda do |statements, *errors, spec: SHOP|
      from = spec.lines.size
      assert_equal errors.map { |at, said| "s.rb:#{from + at}: #{said}" }, mistakes("#{spec}#{statements}\n"), statements
    end
    home  = ":%s is not a place or a thing.%s"
    take  = "action :take, \"to take a jar\", reads: :jar, by: :clerk, also_outside: true\n"
    # The place of a thing: an unknown name in in:, its own or higher up, a string, itself.
    refused.(%(#{take}define :jar, "a jar", in: :til), [2, format(home, "til", " Did you mean :till?")])
    refused.(%(#{take}define :jar, "a jar", in: :box\ndefine :box, "a box", in: :cellar), [3, format(home, "cellar", "")])
    refused.(%(#{take}define :jar, "a jar", in: "till"), [2, '"till" is not a name; a symbol goes here'])
    refused.(%(#{take}define :jar, "a jar", in: :clerk), [2, format(home, "clerk", "")])
    refused.(%(#{take}define :jar, "a jar", in: :jar), [2, ":jar does not live in itself (in:)"])
    refused.(%(#{take}define :jar, "a jar"\ndefine :jar, "a jar", in: :till),
             [3, ":jar was already introduced at s.rb:12"])
    refused.(%(#{take}define :jar, "a jar"), [1, "also_outside: means nothing: :jar does not live in any place"])
    refused.(%(action :build, "to build", creates: :hall, by: :clerk, also_outside: true\n) +
             %(place :hall, "a hall", in: :til do\n  accessed_by :clerk\nend),
             [1, "also_outside: means nothing: :hall does not live in any place"],
             [2, format(home, "til", " Did you mean :till?")])   # creating a place never asks who belongs to it
    # The thing that one belongs through.
    hall = %(place :hall, "a hall" do\n  accessed_by :clerk, through: :pass\nend\n)
    refused.(%(#{hall}define :pass, "a pass", in: :hal, of: :clerk), [4, format(home, "hal", " Did you mean :hall?")])
    refused.(%(#{hall}define :pass, "a pass", in: :pass, of: :clerk), [4, ":pass does not live in itself (in:)"])
    refused.(%(#{hall}define :pass, "a pass", in: :hall, of: :clark),
             [4, ":clark is not an actor. Did you mean :clerk?"])
    refused.(%(#{hall}define :pass, "a pass", of: :clerk\ndefine :pass, "a pass", in: :hall, of: :clerk),
             [5, ":pass was already introduced at s.rb:14"])
    refused.(%(#{hall}define :pass, "a pass", in: :till, of: :clerk),
             [2, ":pass must stand in: :hall and be somebody's (of:) for anyone to belong through it"])
    # The creator, and whose the thing is.
    drop = %(action :drop, "to drop a jar", deletes: :jar, by: :clerk, if: %s\n)
    jar  = %(define :jar, "a jar", in: :till\n)
    refused.(%(#{jar}#{format(drop, ":creator")}action :fill, "to fill a jar", creates: :jr, by: :clerk),
             [3, ":jr is not a place, a thing or an actor."])
    refused.(%(#{jar}#{format(drop, ":creator")}action :fill, "to fill a jar", creates: [:jar], by: :clerk),
             [3, "creates: takes one name, not a list; write one action for each thing"])
    refused.(%(#{jar}#{format(drop, ":creator")}),
             [2, ":creator means nothing for :jar: no action creates it, directly or by an effect (creates:)"])
    refused.(%(#{jar}#{format(drop, ":own")}define :jar, "a jar", in: :till, of: :clerk),
             [3, ":jar was already introduced at s.rb:11"])
    # The thing of an action, for the conditions in its block and the steps that take it.
    refused.(%(action :pay, "to pay", on: :bank do\n  allow :clerk, if: :open\n  allow :clerk, unless: :own\n) +
             %(  never if: :creator\n  effect "paid", if: :closed, only: :open\nend\n) +
             %(scenario :x, :clerk, "x" do\n  step :clerk, :pay, if: :open\nend),
             [1, ":bank is not a place, a thing or an actor."])
    # The values of an entity, when the line that says them is refused.
    crate = %(define :crate, "a crate" do\n  %s\nend\n) +
            %(action :close, "to close", changes: :crate, by: :clerk, if: :big\n)
    list  = " lists at least two values as names; a sentence stands after the name of a value (name: \"sentence\"), and " \
            "a feature starts with its name and sentence"
    refused.(format(crate, 'kinds :small, "big"'), [2, "kinds#{list}"])
    refused.(format(crate, 'states "big", :small'), [2, "states#{list}"])
    refused.(format(crate, 'flag "big", "it is big"'),
             [2, "flag: the name is a symbol (:name), and the sentence after it is a quoted string that is not empty"])
    refused.(%(#{format(crate, 'kinds :small, "big"')}rule :r, "a rule", about: :big), [2, "kinds#{list}"])
    refused.(format(crate, "kinds :small, :large"),
             [4, ":big is not a state, a kind, a value of a feature, a flag or a role in :crate, nor a setting, nor the word :creator or :own."])
    # Who may take a step, when the action or the role does not hold.
    step = %(scenario :x, :clerk, "x" do\n  step :clerk, :look\nend\n)
    who  = "is not an actor or a role."
    refused.(%(#{step}action :look, "to look", reads: :sale, by: :clark), [4, ":clark #{who} Did you mean :clerk?"])
    refused.(%(#{step}action :look, "to look", reads: :sale do\n  allow :clark\nend),
             [5, ":clark #{who} Did you mean :clerk?"])
    refused.(%(#{step}action :look, "to look", reads: :sale),
             [4, "action :look does not say who may: no by: in the header, no allow in the block"])
    guest = %(actor :guest, "a guest"\n)
    refused.(%(#{step}#{guest}action :look, "to look", reads: :sale, by: :guest do\n  allow :clerk\nend),
             [5, "action :look has by: in the header and allow in the block; write several possibilities in the block"])
    refused.(%(#{step}#{guest}action :look, "to look", reads: :sale, by: :guest\n) +
             %(action :look, "to look", reads: :sale, by: :clerk), [6, ":look was already introduced at s.rb:15"])
    refused.(%(#{step}#{guest}action :look, "to look", reads: :sale, by: :guest),
             [2, ":clerk may not :look; these may: :guest"])
    role = %(actor :host, "a host" do\n  role :lead, "leads"\n  role :deputy, "helps", is: :leed\nend\n) +
           %(action :look, "to look", reads: :sale, by: :lead\nscenario :x, :host, "x" do\n  step :deputy, :look\nend)
    refused.(role, [3, ":leed is not another role of the actor :host. Did you mean :lead?"])
    # A name introduced twice, once as something else.
    refused.(%(define :guest, "a guest book"\nactor :guest, "a guest"\n) +
             %(action :look, "to look", reads: :sale, by: :guest\nscenario :x, :guest, "x" do\n  step :guest, :look\nend),
             [2, ":guest was already introduced at s.rb:11"])
  end

  # The same, check by check: for each one that speaks of a statement from what another says, the other is refused.
  def test_no_check_judges_a_statement_by_a_refused_one
    refused = lambda do |statements, *errors|
      from = SHOP.lines.size
      assert_equal errors.map { |at, said| "s.rb:#{from + at}: #{said}" }, mistakes("#{SHOP}#{statements}\n"), statements
    end
    list  = " lists at least two values as names; a sentence stands after the name of a value (name: \"sentence\"), and " \
            "a feature starts with its name and sentence"
    named = "the name is a symbol (:name), and the sentence after it is a quoted string that is not empty"
    twice = ->(name, at) { ":#{name} was already introduced at s.rb:#{SHOP.lines.size + at}" }
    host  = "actor :host, \"a host\" do\n  role :lead, \"leads\"\n  role :deputy, \"helps\"\nend\n"
    take  = ->(who, what = ":look") { "scenario :x, :clerk, \"x\" do\n  step #{who}, #{what}\nend" }
    # Who may take a step: an allow line that names nobody, a role of two actors.
    refused.(%(#{host}action :look, "to look", reads: :sale do\n  allow if: "it rains"\n  allow :lead\nend\n#{take.(":deputy")}),
             [6, "allow names at least one actor or role: allow :who"])
    refused.(%(#{host}actor :guest, "a guest" do\n  role :lead, "leads"\nend\n) +
             %(action :look, "to look", reads: :sale, by: :lead\n#{take.(":guest")}), [6, twice.("lead", 2)])
    refused.(%(#{host}actor :guest, "a guest" do\n  role :lead, "leads"\nend\n) +
             %(action :look, "to look", reads: :sale do\n  allow :lead\nend\n#{take.(":guest")}), [6, twice.("lead", 2)])
    # The thing a step's if: is about, when two actions have the name.
    refused.(%(define :jar, "a jar" do\n  states :full, :void\nend\naction :look, "to look", on: :sale, by: :clerk\n) +
             %(action :look, "to look", on: :jar, by: :clerk\n#{take.(":clerk", ":look, if: :full")}), [5, twice.("look", 4)])
    # The values of an entity, when names in the refused line stand in a list or in { … }.
    crate = "define :crate, \"a crate\" do\n  %s\nend\naction :close, \"to close\", changes: :crate, by: :clerk, if: :big\n"
    ["kinds [:small, :big]", "kinds({ small: \"s\", big: \"b\" })"].each { refused.(format(crate, it), [2, "kinds#{list}"]) }
    refused.(format(crate, "states [:small, :big]"), [2, "states#{list}"])
    refused.(format(crate, "states :size, \"its size\", [:small, :big]"), [2, "states#{list}"])
    refused.(format(crate, "flag [:big], \"it is big\""), [2, "flag: #{named}"])
    # A name that is missing there, with something else in its place, may be any name.
    refused.(format(crate, "kinds :small, nil"), [2, "kinds#{list}"])
    refused.(format(crate, "flag nil, \"it is big\""), [2, "flag: #{named}"])
    refused.(%(define :crate, "a crate" do\n  states :small, "big", :huge\nend\n) +
             %(action :fill, "to fill", changes: :crate, from: :small, to: :huge, by: :clerk), [2, "states#{list}"])
    refused.(%(define :crate, "a crate" do\n  one [:big], "a big one"\nend\nrule :r, "r", about: :big), [2, "one: #{named}"])
    refused.(%(define :crate, "a crate" do\n  states [:small, :big]\n  starts_as :big\nend\n) +
             %(action :close, "to close", changes: :crate, from: :small, to: :big, by: :clerk do\n) +
             %(  effect "e", changes: :crate, to: :small, only: :big\nend\n#{take.(":clerk", ":close, if: :big")}), [2, "states#{list}"])
    # A feature whose sentence is refused is no second life, and no other line is judged by its values.
    box = "define :box, \"a box\" do\n%send\n"
    refused.(format(box, "  states :look, 5, :plain, :gilt\n  states :shut, :open\n"), [2, "states#{list}"])
    refused.(format(box, "  states :shut, :open\n  states :look, 5, :plain, :gilt\n"), [3, "states#{list}"])
    refused.(format(box, "  states :look, 5, :plain, :gilt\n  starts_as :plain\n  starts_as :gilt\n"), [2, "states#{list}"])
    # The roles of an actor said twice.
    refused.(%(#{host}actor :host, "a host" do\n  role :temp, "for a day"\n  role :aide, "aids", is: :temp\nend\n) +
             %(action :ban, "to ban", changes: :host, by: :clerk, if: :temp), [5, twice.("host", 1)])
    # The creator: the action or the effect that would create the thing is refused.
    jar  = "define :jar, \"a jar\", in: :till\n"
    drop = "action :drop, \"to drop\", deletes: :jar, by: :clerk, if: :creator\n"
    refused.("#{jar}#{drop}action :fill, \"to fill\", creates: :jar, reads: :sale, by: :clerk",
             [3, "action :fill says what it does to a thing with exactly one of: creates: reads: changes: deletes: on:"])
    refused.("#{jar}#{drop}action :fill, \"to fill\", on: :sale, by: :clerk do\n  effect \"y\", creates: :jar, changes: :sale\nend",
             [4, "effect names at most one thing: creates:, changes: or deletes:"])
    refused.("#{jar}#{drop}effect :fil, \"y\", creates: :jar", [3, ":fil is not an action or an event."])
    refused.("#{jar}#{drop}event :fill, \"fills\", creates: :jar\naction :fill, \"to fill\", creates: :jar, by: :clerk",
             [4, twice.("fill", 3)])
    # The thing of an action that names two, for all that is said of it.
    refused.(%(define :jar, "a jar" do\n  states :full, :void\nend\n) +
             %(action :fill, "to fill", reads: :sale, changes: :jar, by: :clerk, if: :full, unless: :own do\n) +
             %(  never if: :void\n  effect "y", if: :void, only: :full\nend\n#{take.(":clerk", ":fill, if: :full")}),
             [4, "action :fill says what it does to a thing with exactly one of: creates: reads: changes: deletes: on:"])
    refused.(%(define :jar, "a jar"\naction :fill, "to fill", reads: :jar, changes: :sale, by: :clerk, also_outside: true),
             [2, "action :fill says what it does to a thing with exactly one of: creates: reads: changes: deletes: on:"])
    # A condition word taken for a name of the spec: what is asked about it is about that name.
    refused.(%(setting :own, "own bags"\naction :pack, "to pack", on: :till, by: :clerk, if: :own),
             [1, ":own is a condition word (if: :own); pick another name"])
    refused.(%(define :jar, "a jar" do\n  flag :creator, "it makes things"\nend\n) +
             %(action :pack, "to pack", on: :jar, by: :clerk, if: :creator),
             [2, ":creator is already a name in the spec; in :jar pick another"])
    # The thing that one belongs through, in a circle.
    refused.(%(place :hall, "a hall" do\n  accessed_by :clerk, through: :pass\nend\n) +
             %(define :pass, "a pass", in: :box, of: :clerk\ndefine :box, "a box", in: :pass),
             [4, "in: goes round in a circle: :pass in: :box (s.rb:14), :box in: :pass (s.rb:15)"])
  end

  # An effect said in another file reads the action it names; where two have the name, nobody can tell which.
  def test_an_effect_of_an_action_said_twice_is_not_judged
    Dir.mktmpdir("vademecum-control") do |dir|
      File.write(File.join(dir, "main.rb"), "#{SHOP}define :jar, \"a jar\" do\n  states :full, :void\nend\n")
      File.write(File.join(dir, "a.rb"), "action :look, \"to look\", on: :sale, by: :clerk\neffect :look, \"y\", if: :full, only: :void\n")
      File.write(File.join(dir, "b.rb"), "action :look, \"to look\", on: :jar, by: :clerk\n")
      error = assert_raises(Vademecum::Error) { Vademecum.load(dir) }
      assert_equal "b.rb:1: :look was already introduced at a.rb:1", error.message
    end
  end

  # A thing that lives in what lives in it lives nowhere, and a role that is what is it adds nothing: one error for the
  # whole circle, at its first line, and nothing said of the statements that lead into it.
  def test_a_circle_is_one_mistake_that_names_its_lines
    circle = ->(*them, option) { "#{option}: goes round in a circle: #{them.map { |a, b, at| ":#{a} #{option}: :#{b} (s.rb:#{at})" }.join(", ")}" }
    lead = %(define :lid, "a lid", in: :a\naction :lift, "to lift", on: :lid, by: :clerk, also_outside: true\n)
    assert_equal ["s.rb:13: #{circle.([:a, :b, 13], [:b, :c, 14], [:c, :a, 15], "in")}"],
                 mistakes(%(#{SHOP}#{lead}define :a, "a", in: :b\ndefine :b, "b", in: :c\ndefine :c, "c", in: :a\n))
    assert_equal ["s.rb:11: #{circle.([:hall, :box, 11], [:box, :hall, 14], "in")}"],
                 mistakes(%(#{SHOP}place :hall, "h", in: :box do\n  accessed_by :clerk\nend\ndefine :box, "b", in: :hall\n))
    # What leads into the circle does so at a later line of it: the circle is still said from its first line on.
    late = %(define :lid, "a lid", in: :c\ndefine :a, "a", in: :b\ndefine :b, "b", in: :c\ndefine :c, "c", in: :a\n)
    assert_equal ["s.rb:12: #{circle.([:a, :b, 12], [:b, :c, 13], [:c, :a, 14], "in")}"], mistakes(SHOP + late)
    assert_equal ["s.rb:11: :a does not live in itself (in:)"], mistakes(%(#{SHOP}define :a, "a", in: :a\n))
    two = %(define :a, "a", in: :b\ndefine :b, "b", in: :a\ndefine :c, "c", in: :d\ndefine :d, "d", in: :c\n)
    assert_equal ["s.rb:11: #{circle.([:a, :b, 11], [:b, :a, 12], "in")}", "s.rb:13: #{circle.([:c, :d, 13], [:d, :c, 14], "in")}"],
                 mistakes(SHOP + two)

    host = %(actor :host, "a host" do\n  role :lead, "leads", is: :deputy\n  role :deputy, "helps", is: :lead\n) +
           %(  role :temp, "for a day", is: :lead\n  role :own_way, "alone"\nend\n) +
           %(action :look, "to look", reads: :sale, by: :own_way\nscenario :x, :host, "x" do\n  step :temp, :look\nend\n)
    assert_equal ["s.rb:12: #{circle.([:lead, :deputy, 12], [:deputy, :lead, 13], "is")}"], mistakes(SHOP + host)
    assert_equal ["s.rb:12: :x is not another role of the actor :host."],
                 mistakes(%(#{SHOP}actor :host, "a host" do\n  role :x, "x", is: :x\nend\n))
  end

  # An option given as nil, an empty list or an empty { … } would read as one that is left out. A free value may be any.
  def test_an_option_that_says_nothing_is_refused
    %w[nil [] {}].each do |empty|
      { **PLACES, "source" => ['rule :x, "x", source: %s', 1] }.each do |option, (statement, line)|
        next unless statement.include?("#{option}: %s") && !%w[b if unless].include?(option)

        said = "#{option}: #{empty} says nothing; write what #{option}: takes, or leave it out"
        said = "#{option}: takes a quoted sentence that is not empty" if
          option == "assumed" || (option == "because" && empty != "nil")
        # What needs the option is said instead: test_the_advice_for_a_value_that_says_nothing_holds.
        said = mistakes(SHOP + format(statement, empty)).first[/#{option}: .* needs exactly .*|by: .* an action says .*/] if
          %w[changes on creates by].include?(option)
        assert_equal ["s.rb:#{SHOP.lines.size + line}: #{said}"], mistakes(SHOP + format(statement, empty)), statement
      end
      said = "s.rb:12: if: #{empty} is no condition. if: on a step takes "
      step = "scenario :x, :clerk, \"x\" do\n  step :clerk, :sell, if: #{empty}\nend\n"
      assert mistakes(SHOP + step).then { it.one? && it.first.start_with?(said) }, empty
      assert loads(%(#{SHOP}setting :x, "x", default: #{empty}\nrule :y, "y" do\n  formula ->(a:) { a }\n) +
                   %(  example a: #{empty}, gives: #{empty}\nend\n))
    end
  end

  # Every option of every word but if: and unless: (what they refuse has a test of its own) and the free default:, in a
  # statement that loads: the text of the option, and the whole. What a message advises for a value that says nothing
  # is followed here to the letter: written as it says, and left out only where it says that this may be done.
  SAYS_NOTHING = {
    role: { is: ["is: :lead", "actor :x, \"x\" do\n  role :lead, \"leads\"\n  role :y, \"y\", is: :lead\nend"] },
    place: { in: ["in: :till", "place :x, \"x\", in: :till do\n  accessed_by :clerk\nend"] },
    define: { in: ["in: :till", 'define :x, "x", in: :till'], of: ["of: :clerk", 'define :x, "x", of: :clerk'] },
    accessed_by: { through: ["through: :pass", "place :x, \"x\" do\n  accessed_by :clerk, through: :pass\nend\n" \
                                               'define :pass, "a pass", in: :x, of: :clerk'] },
    one: { is: ["is: :sale", "define :x, \"x\" do\n  one :y, \"y\", is: :sale\nend"],
           optional: ["optional: true", "define :x, \"x\" do\n  one :y, \"y\", optional: true\nend"] },
    many: { is: ["is: :sale", "define :x, \"x\" do\n  many :y, \"y\", is: :sale\nend"] },
    action: { **Vademecum::CRUD.to_h { [it, ["#{it}: :sale", "action :x, \"x\", #{it}: :sale, by: :clerk"]] },
              from: ["from: :open", 'action :x, "x", changes: :sale, from: :open, to: :closed, by: :clerk'],
              to: ["to: :closed", 'action :x, "x", changes: :sale, to: :closed, by: :clerk'],
              by: ["by: :clerk", 'action :x, "x", on: :sale, by: :clerk'],
              also_outside: ["also_outside: true", 'action :x, "x", on: :sale, by: :clerk, also_outside: true'],
              via: ["via: :bank", 'action :x, "x", on: :sale, by: :clerk, via: :bank'] },
    event: { **Vademecum::CRUD.to_h { [it, ["#{it}: :sale", "event :x, \"x\", #{it}: :sale"]] },
             from: ["from: :open", 'event :x, "x", changes: :sale, from: :open, to: :closed'],
             to: ["to: :closed", 'event :x, "x", changes: :sale, to: :closed'],
             via: ["via: :bank", 'event :x, "x", on: :sale, via: :bank'] },
    allow: { also_outside: ["also_outside: true", "action :x, \"x\", on: :sale do\n  allow :clerk, also_outside: true\nend"] },
    never: {}, starts_as: {},
    effect: %w[creates changes deletes].to_h { [it.to_sym, ["#{it}: :sale", "effect \"y\", #{it}: :sale"]] }
      .merge(to: ["to: :open", 'effect "y", changes: :sale, to: :open'], sets: ["sets: :late", 'effect "y", changes: :sale, sets: :late'],
             clears: ["clears: :late", 'effect "y", changes: :sale, clears: :late'], via: ["via: :bank", 'effect "y", via: :bank'],
             only: ["only: :open", 'effect "y", only: :open'])
      .transform_values { |part, effect| [part, "action :x, \"x\", on: :sale, by: :clerk do\n  #{effect}\nend"] },
    scenario: { status: ["status: :draft", "scenario :x, :clerk, \"x\", status: :draft do\n  step :clerk, :sell\nend"] },
    step: {}, journey: { through: ["through: [:y]", "journey :x, :clerk, \"x\", through: [:y]\nscenario :y, :clerk, \"y\" do\n  step :clerk, :sell\nend"] },
    rule: { source: ['source: "the law"', 'rule :x, "x", source: "the law"'] },
    limit: { per: ["per: [1, :days]", 'limit :x, "x", 1, :attempts, per: [1, :days]'] },
    setting: { by: ["by: :clerk", 'setting :x, "x", by: :clerk'] },
    question: { recommended: ['recommended: "yes"', 'question "x?", recommended: "yes"'], assumed: ['assumed: "yes"', 'question "x?", assumed: "yes"'] }
  }.freeze

  def test_the_advice_for_a_value_that_says_nothing_holds
    shop = SHOP.sub("states :open, :closed", "\\0\n  flag :late, \"late\"")
    assert_equal Vademecum::OPTIONS.transform_values { (it - %i[if unless default]).sort },
                 SAYS_NOTHING.transform_values { it.keys.sort }, "every option has its statement here"
    needs = {}
    try = lambda do |word, option, part, whole|
      %w[nil [] {}].each do |empty|
        said = mistakes("#{shop}#{whole.sub(part) { "#{option}: #{empty}" }}\n")
        assert_equal 1, said.size, "#{word} #{option}: #{said}"
        assert loads("#{shop}#{whole}\n"), "written as it says"
        if said.first.include?("leave it out")
          assert loads("#{shop}#{whole.sub(/, #{Regexp.escape(part)}/, "")}\n"), "#{word} without #{option}: #{said}"
        elsif said.first.include?("says nothing")
          needs["#{word} #{option}"] = said.first[/(?<=says nothing; ).*/]
          assert_match(/ #{Regexp.escape(empty)} says nothing; /, said.first)
          assert mistakes("#{shop}#{whole.sub(/, #{Regexp.escape(part)}/, "")}\n"), "it is needed there"
        end
      end
    end
    SAYS_NOTHING.each { |word, options| options.each { |option, (part, whole)| try.(word, option, part, whole) } }
    reasons = { because: 'because: "so"', about: "about: :sale" }
    reasons.each do |option, part|
      ["define :x, \"x\", #{part}", "define :x, \"x\" do\n  kinds :a, :b, #{part}\nend", "define :x, \"x\" do\n  states :a, :b, #{part}\nend",
       "rule :x, \"x\" do\n  formula ->(a:) { a }\n  example a: 1, gives: 1, #{part}\nend"].each { try.(:any, option, part, it) }
    end
    does = "needs exactly one of creates: reads: changes: deletes: on:, with the name of a place, a thing or an actor"
    assert_equal({ **Vademecum::CRUD.to_h { ["action #{it}", "action #{does}"] },
                   "action by" => "an action says who may: by: :who in the header, or allow :who in the block",
                   **Vademecum::CRUD.to_h { ["event #{it}", "event #{does}"] },
                   "journey through" => "journey needs through: [scenarios in order]" }, needs)

    # Where another part of the statement needs the option, or does without it.
    thing = ["changes: :sale", "action :x, \"x\", on: :sale, by: :clerk do\n  effect \"y\", changes: :sale, %s: %s\nend"]
    { to: ":open", sets: ":late", clears: ":late" }.each { |mark, value| try.(:marks, :changes, thing[0], format(thing[1], mark, value)) }
    assert_equal "to:, sets: and clears: need changes:, with the name of the thing they are about", needs["marks changes"]
    try.(:states, :changes, "changes: :sale", 'action :x, "x", changes: :sale, from: :open, to: :closed, by: :clerk')
    assert_match(/leave it out\z/, mistakes("#{shop}action :x, \"x\", on: :sale, creates: nil, by: :clerk\n").first)
    assert loads("#{shop}action :x, \"x\", on: :sale do\n  allow :clerk\nend\n"), "by: nil is told of allow too"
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
    files = Dir[File.join(ROOT, "{lib,bin,hooks}", "**", "*")].select { File.file?(it) }
    code  = files.flat_map { File.readlines(it, encoding: Encoding::UTF_8) }
    assert_empty code.grep_v(/\A\s*#/).grep(/method_missing|define_method|\beval\b|instance_eval|class_eval|send\(/)
    said = Vademecum.load(File.join(ROOT, SPECS.fetch(:campfire))).said
    assert said.all? { Ractor.shareable?(it) }
    assert_raises(FrozenError) { said.first.opts[:about] = :x }
  end

  # What a Book keeps of its own lookups, once every answer has asked them, is frozen all the way down, so that no
  # answer can change a later one. A memo fills as it is asked, so only what it holds is looked at; a statement is
  # the spec's own, frozen by the loader (a formula is code).
  def test_what_a_book_keeps_is_frozen
    older = %i[@said @below @intro @inner @gaps @permissions @idle]   # set when it is built, or not memos of lookups
    frozen = lambda do |value|
      case value
      when Vademecum::Statement then true
      when Hash then value.values.all?(&frozen)
      when Array then value.frozen? && value.all?(&frozen)
      when Data then value.frozen? && value.to_h.values.all?(&frozen)
      else value.frozen?
      end
    end
    SPECS.each_value do |spec|
      book = Vademecum.load(File.join(ROOT, spec))
      [book.summary, book.gaps_report, book.status, book.stats, book.draw, book.sketch, book.cases,
       book.page(written: "x")]
      kept = book.instance_variables - older
      assert_operator kept.size, :>=, 10, spec
      assert_empty kept.reject { frozen.(book.instance_variable_get(it)) }, spec
    end
  end

  private
    # What loading a spec of one file, s.rb, says is wrong with it, line by line.
    def mistakes(spec)
      Dir.mktmpdir("vademecum-control") do |dir|
        File.write(File.join(dir, "s.rb"), spec)
        assert_raises(Vademecum::Error, spec) { Vademecum.load(dir) }.message.lines(chomp: true)
      end
    end

    # A spec of one file that loads.
    def loads(spec)
      Dir.mktmpdir("vademecum-control") do |dir|
        File.write(File.join(dir, "s.rb"), spec)
        Vademecum.load(dir)
      end
    end

    def verdict(what, spec, file, text, replacement, fragments, line = nil)
      Dir.mktmpdir("vademecum-control") do |dir|
        FileUtils.cp_r(File.join(ROOT, SPECS.fetch(spec), "."), dir)
        path = File.join(dir, file)
        source = File.read(path, encoding: Encoding::UTF_8)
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
