# frozen_string_literal: true

# The permission cases. The hand-written lists of the choir and of the accounting example, by name and in order; of
# accounting, the words as printed compared for four actions (every case of issue and of book, the allowed case of
# mark_paid and of let_out_accountant); the counts of Campfire and ten of its actions by name; one small spec for every
# rule of what gives a case and of what is left to a reading, each compared whole; how far each action stands; the
# names that cannot be used; the shape and width of the lines; the same output twice; what the command answers for a
# name that is not a scenario, a journey or an action.
# Run: ruby test/cases_test.rb   (TMPDIR decides where the files go)

require "minitest/autorun"
require "stringio"
require "tmpdir"
require_relative "../lib/vademecum"
require_relative "../lib/vademecum/command_line"

class CasesTest < Minitest::Test
  ROOT  = File.expand_path("..", __dir__)
  BOOKS = %w[accounting campfire].to_h { [it, Vademecum.load(File.join(ROOT, "examples", it))] }.freeze
  CASES = Vademecum::CommandLine::CASES
  WIDE  = Vademecum::Book::WIDE
  NAME  = /\A  ([\p{L}\p{N}_?-]+(?:\.[\p{L}\p{N}_]+)+)(?:  |\z)/   # a case line: two spaces, then the name of the case
  # Twenty flags of a box, and an allow line for each: what a box holds, and the conditions of the lines.
  TWENTY = [(1..20).map { "flag :f#{it}, \"flag #{it}\"" }, (1..20).map { "if: :f#{it}" }].freeze
  # Who acts in the small specs: a guest, and three roles of an account; a room that one belongs to through
  # a membership, a lobby that every member belongs to, a note that is somebody's; two settings.
  BASE = <<~RUBY
    product :p, "a product"
    actor :guest, "not signed in"
    actor :user, "an account" do
      role :member, "a member"
      role :administrator, "an administrator", is: :member
      role :bot, "a bot"
      states :active, :gone
    end
    place :room, "a room" do
      accessed_by :member, :bot, through: :membership
      kinds :open, :closed, :direct
      flag :archived, "archived"
    end
    place :lobby, "a lobby" do
      accessed_by :member
    end
    define :membership, "a membership", in: :room, of: :user
    define :message, "a message", in: :room
    define :notice, "a notice", in: :lobby
    define :note, "a note", of: :user do
      states :draft, :published
      states :size, "how long it is", short: "short", long: "long"
    end
    setting :quiet, "quiet hours", by: :administrator, default: false
    setting :cap, "the largest file", by: :administrator, default: "no limit"
  RUBY

  # The choir of the README, and the accounting example: the lists of the design, with from: in the words.

  def test_the_choir
    readme = File.read(File.join(ROOT, "README.md"), encoding: Encoding::UTF_8)[/^```ruby\n(.*?)^```/m, 1]
    book = tiny(readme, "")
    assert_equal %w[plan_rehearsal.conductor.allowed plan_rehearsal.singer.refused reply.singer.allowed
                    reply.conductor.refused see_answers.conductor.allowed see_answers.singer.refused], all(book)
    text = book.cases
    assert_includes text, "\nOf scenarios in progress: 6 cases, from 3 actions.\n"
    assert_includes text, <<~TEXT
      :plan_rehearsal — to plan a rehearsal; creates :rehearsal   (main.rb:10)
          of scenarios in progress
        plan_rehearsal.conductor.allowed  :conductor may: no conditions
        plan_rehearsal.singer.refused     :singer may not: by: does not name them
          1 question about :called_off (what it acts on, a condition or who acts):
            vademecum about called_off
    TEXT
    assert_includes text, "Left to a reading: 0.\n"
    refute_includes text, "Left to a reading ("
    refute_includes text, "Names that cannot be used"
    refute_includes text, "The one named is that actor"
    refute_includes text, "(from:)"
    assert_includes text, "\nA question under an action holds all its cases until the owner answers.\n"
    assert_equal "\nNot cases: what follows an action, rules, limits, events, who sets a setting.", text[/\n[^\n]*\z/]
  end

  def test_the_accounting_example
    book = BOOKS["accounting"]
    gated = %w[let_in_accountant let_out_accountant add_customer draft_invoice issue send mark_paid].product(
      %w[owner.allowed owner.outside.refused accountant.refused]).map { it.join(".") }
    assert_equal ["create_company.owner.allowed", "create_company.accountant.refused", *gated,
                  "book.accountant.issued.allowed", "book.accountant.not_issued.refused",
                  "book.accountant.outside.refused", "book.owner.refused"], all(book)
    text = book.cases
    assert_equal <<~TEXT.lines.first(2).join, text.lines.first(2).join
      Permission cases of :accounting: 27 cases from 9 actions, for :owner and :accountant: 9 allowed (1
          of them under a never left to a reading), 18 refused. Left to a reading: 1.
    TEXT
    assert_includes text, <<~TEXT
      :issue — to issue an invoice; changes :invoice from :draft to :issued   (accounting.rb:39)
        issue.owner.allowed
            :owner may when :invoice is :draft (from:); they belong to :company (they have :access)
        issue.owner.outside.refused  :owner may not when they do not belong to :company
        issue.accountant.refused     :accountant may not: by: does not name them
    TEXT
    assert_includes text, "  mark_paid.owner.allowed\n      :owner may when :invoice is :issued (from:); they belong " \
                          "to :company (they have :access)\n"
    assert_includes text, "  let_out_accountant.owner.allowed\n      :owner may; they belong to :company (they have " \
                          ":access); unless a never left to a reading\n      holds: accounting.rb:22\n"
    assert_includes text, <<~TEXT
      :book — to book an invoice; acts on :invoice   (accounting.rb:42)
        book.accountant.issued.allowed
            :accountant may when :invoice is :issued; they belong to :company (they have :access)
        book.accountant.not_issued.refused
            :accountant may not when :invoice is not :issued (it is :draft or :paid)
        book.accountant.outside.refused  :accountant may not when they do not belong to :company
        book.owner.refused               :owner may not: by: does not name them
          question about this name: May the accountant book an invoice that is already paid?
            (accounting.rb:70)
    TEXT
    assert_equal <<~TEXT.chomp, text[/^Left to a reading \(.*/m]
      Left to a reading (1): no case is worked out for these; read them in the spec.
        :let_out_accountant — never if: "it is the business owner's own right to enter": a condition
            written as a sentence   (accounting.rb:22)

      Not cases: what follows an action, rules, limits, events, who sets a setting. The state an action
          moves a thing from (from:) gives no case of its own: it stands in the words, and no case is
          printed where it cannot hold.
    TEXT
    assert_equal [16, 8, 6], %i[get_paid open_the_books change_accountant].map { all(book, it).size }
  end

  def test_the_head_says_what_a_case_and_a_refusal_are
    assert_includes BOOKS["accounting"].cases, <<~TEXT
      Write one test per case, with its name in the test's title or in a comment. The one named tries the
          action in the situation its words give (the name carries only part of it), and the system
          carries it out (allowed) or does not (refused). A refused case starts from an allowed case of
          the same action and makes true what its words say; whatever they do not name stays as in that
          allowed case, as far as the spec lets it. Its test counts only next to a passing test of that
          allowed case.
      A question under an action holds all its cases until the owner answers.

    TEXT
    head = BOOKS["accounting"].cases[/^Write one test per case.*?allowed case\./m]
    guide = File.read(File.join(ROOT, "docs", "building.md"), encoding: Encoding::UTF_8)
    assert_includes flat(guide), flat(head), "the guide says it in the same words"
    assert_includes BOOKS["campfire"].cases, <<~TEXT, "a spec with roles"
          allowed case.
      The one named is that actor, or has that role and the roles it is (is:), and no other role.
      A question under an action holds all its cases until the owner answers.

    TEXT
    text = Dir.mktmpdir("vademecum-cases") do |dir|
      File.write(File.join(dir, "main.rb"), %(product :p, "a product"\nactor :clerk, "a clerk"\n))
      File.write(File.join(dir, "desk.rb"), <<~RUBY)
        area :desk, "the desk"
        define :form, "a form"
        action :file, "to file a form", creates: :form, by: :clerk
      RUBY
      Vademecum.load(dir).cases
    end
    assert_equal "Permission cases of :p: 1 case from 1 action, for :clerk: 1 allowed, 0 refused. Left to a reading:",
                 text.lines.first.chomp
    assert_includes text, "\nIn the area :desk (1 case):\n"
    refute_includes text, "A question under an action"
    assert_includes text, "\nOf no scenario: 1 case, from 1 action.\n"
  end

  # Campfire: the counts of the design, and the ten actions its review set out by hand.

  def test_campfire_in_numbers
    book = BOOKS["campfire"]
    found = book.lines(:action).flat_map { book.permission(it).cases }
    assert_equal [238, 72, 166], [found.size, found.count(&:allowed), found.count { !it.allowed }]
    assert_equal({ possibility: 72, gate: 26, not_named: 102, condition: 34, otherwise: 2, never: 2 },
                 found.group_by(&:source).transform_values(&:size))
    text = book.cases
    assert_includes text, <<~TEXT
      Permission cases of :campfire: 238 cases from 44 actions, for :guest, :member, :administrator and
          :bot: 72 allowed (5 of them under a never left to a reading), 166 refused. Left to a reading: 7.
      Of no scenario: 118 cases, from 20 actions.
    TEXT
    assert_includes text, "\nLeft to a reading (7): no case is worked out for these; read them in the spec.\n"
    refute_includes text, "Names that cannot be used"
    assert_includes text, "\nNo cases for :operator: no action names it in by: or allow.\n"
    refute found.any? { it.who == :operator }
    assert_equal 23, all(book, :phone_next_to_laptop).size
  end

  def test_ten_actions_of_campfire
    book = BOOKS["campfire"]
    { edit_room: "member.creator.allowed member.not_creator.refused member.outside.refused " \
                 "member.creator.direct.refused administrator.allowed administrator.outside.refused " \
                 "administrator.direct.refused guest.refused bot.refused",
      delete_room: "member.creator.allowed member.direct.allowed member.otherwise.refused member.outside.refused " \
                   "administrator.allowed administrator.outside.refused guest.refused bot.refused",
      create_room: "member.direct.allowed member.not_rooms_by_admins_only.allowed member.otherwise.refused " \
                   "administrator.allowed guest.refused bot.refused",
      post: "member.allowed member.outside.refused administrator.allowed administrator.outside.refused bot.allowed " \
            "bot.outside.refused guest.refused",
      remove_boost: "member.creator.allowed member.not_creator.refused member.outside.refused " \
                    "administrator.creator.allowed administrator.not_creator.refused administrator.outside.refused " \
                    "bot.creator.allowed bot.not_creator.refused bot.outside.refused guest.refused",
      add_emoji: "member.not_emoji_by_admins_only.allowed member.emoji_by_admins_only.refused administrator.allowed " \
                 "guest.refused bot.refused",
      request_password_reset: "guest.member.outgoing_mail.allowed guest.not_member.refused " \
                              "guest.not_outgoing_mail.refused member.refused administrator.refused bot.refused",
      reset_password: "guest.not_member.refused guest.not_outgoing_mail.refused member.refused administrator.refused " \
                      "bot.refused",
      change_credentials: "member.own.allowed member.not_own.refused administrator.own.allowed " \
                          "administrator.not_own.refused guest.refused bot.refused",
      change_role: "administrator.member.allowed administrator.not_member.refused guest.refused member.refused " \
                   "bot.refused" }.each do |action, names|
      assert_equal names.split.map { "#{action}.#{it}" }, all(book, action), action
    end
    assert_includes book.cases(:edit_room),
                    "  edit_room.member.not_creator.refused\n" \
                    "      :member who is not :administrator may not when they did not create it   (rooms.rb:38)\n" \
                    "  edit_room.member.outside.refused  :member may not when they do not belong to :room   " \
                    "(rooms.rb:38)\n" \
                    "  edit_room.member.creator.direct.refused\n" \
                    "      :member may not when they created it themselves (:create_room) and :room is :direct: " \
                    "never\n      wins   (rooms.rb:40)\n"
    assert_match(/^  create_room\.guest\.refused +:guest may not: no allow line names them$/, book.cases(:create_room))
    assert_includes book.cases(:request_password_reset),
                    "  request_password_reset.guest.not_member.refused\n" \
                    "      :guest may not when :user is not :member (:administrator is also :member)\n"
    assert_includes book.cases(:subscribe),
                    "  subscribe.member.own.allowed      :member may when the new :push_subscription is theirs (of:)\n"
    assert_match(/^    no allowed case: a refusal alone passes on a system that does nothing$/,
                 book.cases(:reset_password))
  end

  # One small spec for each rule of what gives a case.

  def test_named_and_not_named_with_by_or_allow
    book = tiny(BASE, <<~RUBY)
      action :post, "to post", creates: :message, by: :member
      action :ban, "to ban", changes: :user, by: :administrator
      action :read, "to read a note", reads: :note, by: [:guest, :bot]
      action :hide, "to hide a note", changes: :note do
        allow :administrator
      end
    RUBY
    assert_equal %w[post.member.allowed post.member.outside.refused post.administrator.allowed
                    post.administrator.outside.refused post.guest.refused post.bot.refused], all(book, :post)
    assert_equal %w[ban.administrator.allowed ban.guest.refused ban.member.refused ban.bot.refused], all(book, :ban)
    assert_equal %w[hide.administrator.allowed hide.guest.refused hide.member.refused hide.bot.refused],
                 all(book, :hide)
    assert_equal ":administrator may: no conditions", said(book, "ban.administrator.allowed")
    assert_equal ":member who is not :administrator may not: by: does not name them", said(book, "ban.member.refused")
    assert_equal ":bot may not: by: does not name them", said(book, "ban.bot.refused")
    assert_equal ":member who is not :administrator may not: no allow line names them",
                 said(book, "hide.member.refused")
    assert_equal ":guest may not: no allow line names them", said(book, "hide.guest.refused")
  end

  def test_a_kind_a_flag_a_value_a_role_a_setting
    book = tiny(BASE, <<~RUBY)
      action :lock, "to lock a room", changes: :room, by: :administrator, if: :open
      action :hide, "to hide a room", changes: :room, by: :administrator, unless: :archived
      action :seal, "to seal a room", changes: :room, by: :administrator, if: :archived
      action :trim, "to trim a note", changes: :note, by: :bot, if: :long
      action :promote, "to promote", changes: :user, by: :administrator, if: :member
      action :mute, "to mute", changes: :user, by: :administrator, if: :quiet
      action :unmute, "to unmute", changes: :user, by: :administrator, unless: :quiet
    RUBY
    rest = %w[bot.refused]   # nothing names :guest, nor :member as such: they are idle here
    gated = %w[administrator.outside.refused] + rest
    assert_equal names(:lock, %w[administrator.open.allowed administrator.not_open.refused] + gated), all(book, :lock)
    assert_equal ":administrator may not when :room is not :open (it is :closed or :direct)",
                 said(book, "lock.administrator.not_open.refused")
    assert_equal names(:hide, %w[administrator.not_archived.allowed administrator.archived.refused] + gated),
                 all(book, :hide)
    assert_equal names(:seal, %w[administrator.archived.allowed administrator.not_archived.refused] + gated),
                 all(book, :seal)
    assert_equal ":administrator may not when :room is not :archived",
                 said(book, "seal.administrator.not_archived.refused")
    assert_equal %w[trim.bot.long.allowed trim.bot.not_long.refused trim.administrator.refused], all(book, :trim)
    assert_equal ":bot may not when :note is not :long (it is :short)", said(book, "trim.bot.not_long.refused")
    assert_equal names(:promote, %w[administrator.member.allowed administrator.not_member.refused] + rest),
                 all(book, :promote)
    assert_equal ":administrator may not when :user is not :member (:administrator is also :member)",
                 said(book, "promote.administrator.not_member.refused")
    assert_equal names(:mute, %w[administrator.quiet.allowed administrator.not_quiet.refused] + rest), all(book, :mute)
    assert_equal ":administrator may not when the setting :quiet is off",
                 said(book, "mute.administrator.not_quiet.refused")
    assert_equal names(:unmute, %w[administrator.not_quiet.allowed administrator.quiet.refused] + rest),
                 all(book, :unmute)
  end

  def test_creator_and_own
    book = tiny(BASE, <<~RUBY)
      action :write, "to write a note", creates: :note, by: :member, if: :own
      action :edit, "to edit a note", changes: :note, by: :member, if: :creator
      action :copy, "to copy a note", creates: :note, by: :member, if: [:creator, :published]
      action :rename, "to rename an account", changes: :user, by: :member, if: :own
    RUBY
    rest = []   # nothing names :guest or :bot: they are idle here
    assert_equal names(:edit, %w[member.creator.allowed member.not_creator.refused administrator.creator.allowed
                                 administrator.not_creator.refused] + rest), all(book, :edit)
    assert_equal ":member may not when they did not create it", said(book, "edit.member.not_creator.refused")
    assert_equal names(:write, %w[member.own.allowed member.not_own.refused administrator.own.allowed
                                  administrator.not_own.refused] + rest), all(book, :write)
    assert_equal ":member may when the new :note is theirs (of:)", said(book, "write.member.own.allowed")
    assert_equal ":member may not when the new :note is not theirs", said(book, "write.member.not_own.refused")
    assert_equal names(:rename, %w[member.own.allowed member.not_own.refused administrator.own.allowed
                                   administrator.not_own.refused] + rest), all(book, :rename)
    assert_equal ":member may not when it is not about themselves", said(book, "rename.member.not_own.refused")
    # creating a thing, one is always its creator: if: :creator gives no case, and its allowed case is left to a reading
    assert_equal names(:copy, %w[member.not_published.refused administrator.not_published.refused] + rest),
                 all(book, :copy)
    assert_includes flat(book.cases(:copy)),
                    "if: :creator on the action that creates the thing: if: [:creator, :published]"
  end

  def test_another_thing_a_list_and_a_list_with_a_sentence
    book = tiny(BASE, <<~RUBY)
      action :wave, "to wave", on: :room, by: :member, if: { user: :active }
      action :tidy, "to tidy a room", changes: :room, by: :administrator, if: [:closed, :quiet]
      action :claim, "to claim a note", changes: :note, by: :guest, if: [:draft, "knows the code"]
      action :pair, "to pair", on: :note, by: :guest, if: { user: :active, room: :open }
    RUBY
    assert_equal %w[wave.member.user_active.allowed wave.member.user_not_active.refused wave.member.outside.refused
                    wave.administrator.user_active.allowed wave.administrator.user_not_active.refused
                    wave.administrator.outside.refused wave.guest.refused], all(book, :wave)
    assert_equal ":member may not when :user is not :active (it is :gone)",
                 said(book, "wave.member.user_not_active.refused")
    assert_equal %w[tidy.administrator.closed.quiet.allowed tidy.administrator.not_closed.refused
                    tidy.administrator.not_quiet.refused tidy.administrator.outside.refused tidy.guest.refused
                    tidy.member.refused], all(book, :tidy)
    assert_equal %w[claim.guest.not_draft.refused claim.member.refused claim.administrator.refused], all(book, :claim)
    assert_includes flat(book.cases(:claim)),
                    ':claim (:guest) — a condition written as a sentence: if: [:draft, "knows the code"]'
    assert_equal %w[pair.member.refused pair.administrator.refused], all(book, :pair)
    assert_includes flat(book.cases(:pair)), ":pair (:guest) — a condition on another thing with a list or with " \
                                             "several pairs: if: {user: :active, room: :open}"
  end

  def test_several_lines_otherwise_and_one_situation_from_two_lines
    book = tiny(BASE, <<~RUBY)
      action :open_room, "to open a room", creates: :room, by: :member
      action :close, "to close a room", changes: :room do
        allow :member, if: :open
        allow :member, if: [:closed, :creator]
      end
      action :clean, "to clean a room", changes: :room do
        allow :bot, if: :open
        allow :bot, if: :closed
        allow :bot, if: :direct
      end
      action :edit, "to edit a note", changes: :note do
        allow :member, if: :own
        allow :administrator, if: :own
      end
    RUBY
    assert_equal %w[close.member.open.allowed close.member.closed.creator.allowed close.member.otherwise.refused
                    close.member.outside.refused close.administrator.open.allowed
                    close.administrator.closed.creator.allowed close.administrator.otherwise.refused
                    close.administrator.outside.refused close.bot.refused], all(book, :close),
                 "an administrator is a member; nothing names the guest"
    assert_includes said(book, "close.member.otherwise.refused"),
                    "none of these holds: :room is :open; :room is :closed and they created it themselves (:open_room)"
    assert_equal %w[clean.bot.open.allowed clean.bot.closed.allowed clean.bot.direct.allowed clean.bot.outside.refused
                    clean.member.refused clean.administrator.refused], all(book, :clean),
                 "the three lines hold every kind of room: no otherwise"
    assert_equal %w[edit.member.own.allowed edit.member.not_own.refused edit.administrator.own.allowed
                    edit.administrator.not_own.refused edit.bot.refused], all(book, :edit)
    assert_equal [at(12), at(13)], kase(book, "edit.administrator.own.allowed").lines.map(&:at)
    assert_equal ":member may not when :note is not theirs   (#{at(12)})", said(book, "edit.member.not_own.refused"),
                 "the administrator is refused there too"
  end

  def test_two_kinds_and_a_second_condition_keep_otherwise
    book = tiny(<<~RUBY, "")
      product :p, "a product"
      actor :clerk, "a clerk"
      define :desk, "a desk" do
        kinds :open, :closed
      end
      action :set_up, "to set up a desk", creates: :desk, by: :clerk
      action :shut, "to shut a desk", changes: :desk do
        allow :clerk, if: :open
        allow :clerk, if: [:closed, :creator]
      end
    RUBY
    assert_equal %w[shut.clerk.open.allowed shut.clerk.closed.creator.allowed shut.clerk.otherwise.refused],
                 all(book, :shut)
    assert_equal ":clerk may not when none of these holds: :desk is :open; :desk is :closed and they created it " \
                 "themselves (:set_up)   (main.rb:8, main.rb:9)", said(book, "shut.clerk.otherwise.refused")
  end

  def test_from_is_in_the_words_and_in_what_can_hold
    book = tiny(<<~RUBY, "")
      product :p, "a product"
      actor :clerk, "a clerk"
      actor :boss, "a boss"
      define :ticket, "a ticket" do
        states :open, :solved, :closed
        flag :urgent, "urgent"
      end
      action :solve, "to solve", changes: :ticket, from: :open, to: :solved, by: :clerk, if: :urgent
      action :close, "to close", changes: :ticket, from: [:open, :solved], to: :closed, by: :boss
      action :reopen, "to reopen", changes: :ticket, from: :closed, to: :open, by: :boss, if: [:closed, :urgent]
      action :fudge, "to fudge", changes: :ticket, from: :open, to: :solved, by: :boss, if: :closed
      action :nudge, "to nudge", changes: :ticket, from: :open, to: :closed, by: :clerk do
        never if: :open
      end
      action :dodge, "to dodge", changes: :ticket, from: :solved, to: :closed, by: :clerk do
        never unless: :open
      end
    RUBY
    assert_equal %w[solve.clerk.urgent.allowed solve.clerk.not_urgent.refused solve.boss.refused], all(book, :solve)
    assert_equal ":clerk may when :ticket is :open (from:) and :ticket is :urgent",
                 said(book, "solve.clerk.urgent.allowed")
    assert_equal %w[close.boss.allowed close.clerk.refused], all(book, :close)
    assert_equal ":boss may when :ticket is :open or :solved (from:)", said(book, "close.boss.allowed")
    assert_equal %w[reopen.boss.closed.urgent.allowed reopen.boss.not_urgent.refused reopen.clerk.refused],
                 all(book, :reopen), "a ticket that is not closed is not a situation of this move"
    assert_equal ":boss may when :ticket is :closed and :ticket is :urgent",
                 said(book, "reopen.boss.closed.urgent.allowed")
    assert_equal %w[fudge.clerk.refused], all(book, :fudge)
    assert_equal %w[nudge.boss.refused], all(book, :nudge)
    assert_equal %w[dodge.boss.refused], all(book, :dodge)
    text = flat(book.cases)
    assert_includes text, ":fudge (:boss) — its conditions cannot all hold at once: from: :open, if: :closed " \
                          "(main.rb:11)"
    assert_includes text, ":nudge (:clerk) — the never at main.rb:13 holds whenever this possibility does (main.rb:12)"
    assert_includes text, ":dodge (:clerk) — the never at main.rb:16 holds whenever this possibility does (main.rb:15)"
  end

  def test_a_role_is_also_the_role_it_is
    book = tiny(<<~RUBY, "")
      product :p, "a product"
      actor :clerk, "a clerk"
      actor :user, "an account" do
        role :member, "a member"
        role :administrator, "an administrator", is: :member
      end
      action :crown, "to crown an account", changes: :user, by: :clerk, if: :administrator do
        never if: :member
      end
      action :promote, "to promote an account", changes: :user, by: :clerk, if: :administrator do
        never unless: :member
      end
      action :demote, "to demote an account", changes: :user, by: :clerk, if: [:administrator, :member]
      action :ignore, "to ignore an account", on: :user do
        allow :clerk, if: :member
        allow :clerk, unless: :administrator
      end
    RUBY
    assert_equal [], all(book, :crown)
    assert_includes book.cases(:crown), "(main.rb:7)\n    of no scenario: stated as fact, and none vouches for it " \
                                        "(gap: An action outside the scenarios)\n    no case: left to a reading " \
                                        "(see the end)\n\n"
    assert_includes flat(book.cases(:crown)), ":crown (:clerk) — the never at main.rb:8 holds whenever this " \
                                              "possibility does (main.rb:7)"
    assert_equal %w[promote.clerk.administrator.allowed promote.clerk.not_administrator.refused], all(book, :promote)
    assert_equal ":clerk may when :user is :administrator", said(book, "promote.clerk.administrator.allowed")
    assert_equal %w[demote.clerk.administrator.member.allowed demote.clerk.not_administrator.refused
                    demote.clerk.not_member.refused], all(book, :demote),
                 "each condition fails on its own: a user who is not a member is no administrator either"
    assert_equal ":clerk may not when :user is not :member (:administrator is also :member)",
                 said(book, "demote.clerk.not_member.refused")
    assert_equal %w[ignore.clerk.member.allowed ignore.clerk.not_administrator.allowed], all(book, :ignore),
                 "a user who is an administrator and not a member cannot be: no otherwise"
    three = tiny(<<~RUBY, "")
      product :p, "a product"
      actor :clerk, "a clerk"
      actor :user, "an account" do
        role :member, "a member"
        role :administrator, "an administrator", is: :member
        role :owner, "an owner", is: :administrator
      end
      action :bless, "to bless an account", changes: :user, by: :clerk, if: :owner do
        never unless: :member
      end
      action :knight, "to knight an account", changes: :user, by: :clerk, if: :owner do
        never if: :member
      end
    RUBY
    assert_equal %w[bless.clerk.owner.allowed bless.clerk.not_owner.refused], all(three),
                 "an owner is an administrator, and so a member: the never cannot hold, and knight has no case"
    assert_equal ":clerk may when :user is :owner", said(three, "bless.clerk.owner.allowed")
    assert_includes flat(three.cases), ":knight (:clerk) — the never at main.rb:12 holds whenever this possibility " \
                                       "does (main.rb:11)"
  end

  def test_the_gate_also_outside_and_who_never_belongs
    book = tiny(BASE, <<~RUBY)
      action :open_room, "to open a room", creates: :room, by: :member
      action :enter, "to enter a room", reads: :room do
        allow :member, if: :open, also_outside: true
        allow :member, if: :closed
      end
      action :knock, "to knock", on: :room, by: :member, if: :open, also_outside: true
      action :peek, "to peek into a room", reads: :room, by: [:guest, :bot]
      action :read_notice, "to read a notice", reads: :notice, by: [:member, :guest, :bot]
      action :look, "to look into a room", reads: :room do
        allow :member
        allow :administrator, also_outside: true
      end
    RUBY
    assert_equal %w[open_room.member.allowed open_room.administrator.allowed open_room.guest.refused
                    open_room.bot.refused], all(book, :open_room), "creating the place has no gate"
    assert_equal %w[knock.member.open.allowed knock.member.not_open.refused knock.member.open.outside.allowed
                    knock.administrator.open.allowed knock.administrator.not_open.refused
                    knock.administrator.open.outside.allowed knock.guest.refused knock.bot.refused], all(book, :knock)
    assert_equal ":member may when :room is :open; also when they do not belong to :room",
                 said(book, "knock.member.open.outside.allowed")
    assert_equal %w[enter.member.open.allowed enter.member.closed.allowed enter.member.otherwise.refused
                    enter.member.open.outside.allowed enter.administrator.open.allowed
                    enter.administrator.closed.allowed
                    enter.administrator.otherwise.refused enter.administrator.open.outside.allowed enter.guest.refused
                    enter.bot.refused], all(book, :enter)
    assert_includes flat(book.cases(:enter)), ":enter (:member, :administrator) — when they do not belong to :room, " \
                                              "under the lines without also_outside: true (#{at(4)})"
    assert_equal %w[peek.bot.allowed peek.bot.outside.refused peek.member.refused peek.administrator.refused],
                 all(book, :peek)
    assert_equal %w[read_notice.member.allowed read_notice.administrator.allowed], all(book, :read_notice),
                 "a place without through: has no outside cases, and who never belongs gets none"
    text = flat(book.cases(:read_notice))
    assert_includes text, "Left to a reading: 2."
    [":read_notice (:guest) — :guest never belongs to :lobby: accessed_by does not name them (#{at(8)}, main.rb:15)",
     ":read_notice (:bot) — :bot never belongs to :lobby: accessed_by does not name them (#{at(8)}, main.rb:15)"]
      .each { assert_includes text, it }
    assert_equal %w[look.member.allowed look.member.outside.refused look.administrator.allowed
                    look.administrator.outside.allowed look.guest.refused look.bot.refused], all(book, :look)
    assert_equal ":member who is not :administrator may not when they do not belong to :room   (#{at(10)})",
                 said(book, "look.member.outside.refused"), "the administrator may from outside"
    assert_equal [], book.permission(book.intro(:look)).readings,
                 "a line without conditions and with also_outside: true lets every outsider in: nothing to read"
  end

  def test_who_never_belongs_is_named_with_the_role_that_belongs
    book = tiny(<<~RUBY, "")
      product :p, "a product"
      actor :user, "an account" do
        role :member, "a member"
        role :administrator, "an administrator", is: :member
      end
      place :club, "a club" do
        accessed_by :administrator, through: :card
      end
      define :card, "a club card", in: :club, of: :user
      define :poster, "a poster", in: :club
      action :tear, "to tear a poster", deletes: :poster, by: :member
    RUBY
    assert_equal %w[tear.administrator.allowed tear.administrator.outside.refused], all(book)
    assert_includes flat(book.cases), "Left to a reading (1): no case is worked out for these; read them in the " \
                                      "spec. :tear (:member) — :member who is not :administrator never belongs to " \
                                      ":club: accessed_by does not name them (main.rb:11, main.rb:7)"
  end

  def test_a_place_inside_a_place_and_in_a_list
    book = tiny(<<~RUBY, "")
      product :p, "a product"
      actor :user, "an account" do
        role :member, "a member"
        role :tenant, "a tenant"
      end
      place :building, "a building" do
        accessed_by :member, :tenant, through: :badge
      end
      define :badge, "a badge", in: :building, of: :user
      place :flat, "a flat", in: :building do
        accessed_by :tenant, through: :key
      end
      define :key, "a key", in: :flat, of: :user
      define :shelf, "a shelf", in: :flat
      place :yard, "a yard" do
        accessed_by :member, through: :pass
      end
      define :pass, "a pass", in: :yard, of: :user
      define :chair, "a chair", in: [:building, :yard]
      action :build_flat, "to make a flat", creates: :flat, by: :tenant
      action :add_shelf, "to add a shelf", creates: :shelf, by: :tenant
      action :chat, "to chat in the building", on: :building, by: [:member, :tenant]
      action :sit, "to sit on a chair", on: :chair, by: :member
    RUBY
    assert_equal %w[build_flat.member.refused add_shelf.member.refused chat.member.allowed chat.member.outside.refused
                    chat.tenant.allowed chat.tenant.outside.refused sit.tenant.refused], all(book)
    text = flat(book.cases)
    [":build_flat (:tenant) — :flat is a place inside the place :building: which belonging it takes is not worked " \
     "out (main.rb:20, main.rb:10)",
     ":add_shelf (:tenant) — its thing lives in :flat, a place inside the place :building: which belonging it takes " \
     "is not worked out (main.rb:21, main.rb:10)",
     ":sit (:member) — :chair has in: a list (:building, :yard): which belonging it takes is not worked out " \
     "(main.rb:23, main.rb:19)"].each { assert_includes text, it }
  end

  def test_a_never_made_of_names
    book = tiny(BASE, <<~RUBY)
      action :rename, "to rename a room", changes: :room do
        allow :member, if: :open
        allow :administrator, unless: :archived
        never if: :direct
        never if: :archived
      end
      action :seal, "to seal a room", changes: :room, by: :administrator, if: :open do
        never unless: :closed
      end
    RUBY
    assert_equal %w[rename.member.open.allowed rename.member.not_open.refused rename.member.outside.refused
                    rename.member.open.archived.refused rename.administrator.open.allowed
                    rename.administrator.not_archived.allowed rename.administrator.otherwise.refused
                    rename.administrator.outside.refused rename.administrator.open.archived.refused
                    rename.administrator.not_archived.direct.refused], all(book, :rename)
    assert_equal ":member who is not :administrator may not when :room is not :open (it is :closed or :direct)",
                 said(book, "rename.member.not_open.refused").sub(/   \(main\.rb:\d+\)\z/, "")
    assert_equal ":member may when :room is :open and :room is not :archived; they belong to :room (they have " \
                 ":membership)   (#{at(2)})", said(book, "rename.member.open.allowed")
    # never unless: :closed holds whenever the room is open: the possibility can never be used
    assert_equal %w[seal.member.refused], all(book, :seal)
    assert_includes book.cases(:seal), "the never at #{at(8)} holds whenever this possibility does"
  end

  def test_two_nevers_with_one_meaning_give_one_refusal
    book = tiny(<<~RUBY, "")
      product :p, "a product"
      actor :clerk, "a clerk"
      define :order, "an order" do
        kinds :retail, :wholesale
        flag :held, "held"
      end
      action :ship, "to ship an order", changes: :order, by: :clerk, if: :retail do
        never if: :held
        never if: [:held, :retail]
      end
      action :pack, "to pack an order", changes: :order, by: :clerk do
        never if: :held
        never if: :held
      end
      action :stack, "to stack an order", changes: :order, by: :clerk do
        never if: :held
        never if: [:held, :retail]
      end
    RUBY
    assert_equal %w[ship.clerk.retail.allowed ship.clerk.not_retail.refused ship.clerk.retail.held.refused
                    pack.clerk.allowed pack.clerk.held.refused stack.clerk.allowed stack.clerk.held.refused
                    stack.clerk.held.retail.refused], all(book)
    assert_equal ":clerk may when :order is :retail and :order is not :held", said(book, "ship.clerk.retail.allowed")
    assert_equal %w[main.rb:8 main.rb:9], kase(book, "ship.clerk.retail.held.refused").lines.map(&:at)
    assert_equal ":clerk may when :order is not :held", said(book, "pack.clerk.allowed")
    assert_equal %w[main.rb:12 main.rb:13], kase(book, "pack.clerk.held.refused").lines.map(&:at)
    assert_equal ":clerk may when :order is not :held", said(book, "stack.clerk.allowed"),
                 "the never that can hold only where another does is said by that one"
    refute_includes book.cases, "Names that cannot be used"
    two = tiny(<<~RUBY, "")
      product :p, "a product"
      actor :clerk, "a clerk"
      define :order, "an order" do
        kinds :retail, :wholesale
        flag :held, "held"
      end
      action :file, "to file an order", changes: :order, by: :clerk do
        never if: [:held, :retail]
        never if: :wholesale
      end
    RUBY
    assert_equal %w[file.clerk.allowed file.clerk.held.retail.refused file.clerk.wholesale.refused], all(two)
    assert_equal ":clerk may when not all of (:order is :held, :order is :retail) and :order is not :wholesale " \
                 "(it is :retail)", said(two, "file.clerk.allowed"), "the list is closed: what follows is not in it"
  end

  def test_nevers_that_together_hold_wherever_a_possibility_does
    book = tiny(<<~RUBY, "")
      product :p, "a product"
      actor :clerk, "a clerk"
      define :order, "an order" do
        states :placed, :paid, :shipped
        kinds :retail, :wholesale
        flag :held, "held"
      end
      action :ship, "to ship an order", changes: :order, from: [:placed, :paid], to: :shipped, by: :clerk do
        never if: :placed
        never if: :paid
      end
      action :hold, "to hold an order", changes: :order, by: :clerk, if: :retail do
        never if: [:retail, :held]
        never unless: :held
      end
      action :send_on, "to send an order on", changes: :order, from: [:placed, :paid], to: :shipped, by: :clerk do
        never if: :shipped
        never if: :placed
        never if: :paid
      end
    RUBY
    assert_equal [], all(book), "no allowed case, and no refusal under nevers that always hold"
    text = flat(book.cases)
    assert_includes text, ":ship (:clerk) — the nevers at main.rb:9 and main.rb:10 together hold whenever this " \
                          "possibility does (main.rb:8)"
    assert_includes text, ":hold (:clerk) — the nevers at main.rb:13 and main.rb:14 together hold whenever this " \
                          "possibility does (main.rb:12)"
    assert_includes text, ":send_on (:clerk) — the nevers at main.rb:18 and main.rb:19 together hold whenever this " \
                          "possibility does (main.rb:16)", "not the never that cannot hold under from:"
    bare = tiny(<<~RUBY, "")
      product :p, "a product"
      actor :clerk, "a clerk"
      define :ticket, "a ticket"
      action :stop, "to stop a ticket", changes: :ticket, by: :clerk do
        never if: []
      end
    RUBY
    assert_equal [], all(bare), "a never without conditions always holds: no allowed case, and no refusal without words"
    assert_includes flat(bare.cases), ":stop (:clerk) — the never at main.rb:5 holds whenever this possibility does " \
                                      "(main.rb:4)"
    outside = tiny(BASE, <<~RUBY)
      action :wave, "to wave into a room", on: :room, by: :member, also_outside: true do
        never if: :archived
        never unless: :archived
      end
    RUBY
    assert_equal [], all(outside), "from outside the room as well"
    assert_includes flat(outside.cases), ":wave (:member, :administrator) — the nevers at #{at(2)} and #{at(3)} " \
                                         "together hold whenever this possibility does (#{at(1)})"
    # Nevers that do not together hold everywhere: the clerk may look when the ticket is not held and is :s1 or :s2.
    # A search that backs out of a value must leave its key open again, or it finds them holding together.
    reset = tiny(<<~RUBY, "")
      product :p, "a product"
      actor :clerk, "a clerk"
      define :ticket, "a ticket" do
        states :s1, :s2, :s3
        flag :held, "held"
      end
      action :look, "to look at a ticket", changes: :ticket, by: :clerk do
        never if: [:held, :s1]
        never if: [:held, :s2]
        never if: [:held, :s3]
        never if: :s3, unless: :held
      end
    RUBY
    assert_equal %w[look.clerk.allowed look.clerk.held.s1.refused look.clerk.held.s2.refused
                    look.clerk.held.s3.refused look.clerk.s3.not_held.refused], all(reset)
    refute_includes flat(reset.cases), "together hold"
  end

  def test_a_failed_condition_is_judged_on_its_own
    book = tiny(<<~RUBY, "")
      product :p, "a product"
      actor :clerk, "a clerk"
      define :order, "an order" do
        states :placed, :paid, :shipped
        kinds :retail, :wholesale
      end
      action :pay, "to pay an order", changes: :order, from: [:placed, :paid], to: :paid, by: :clerk, if: :paid,
             unless: :placed
      action :sort, "to sort an order", changes: :order, by: :clerk, if: :retail, unless: :wholesale
      action :check, "to check an order", changes: :order, by: :clerk, if: [:paid, { order: :paid }]
      action :settle, "to settle an order", changes: :order, from: :paid, to: :shipped, by: :clerk,
             if: [:paid, :retail]
    RUBY
    assert_equal %w[pay.clerk.paid.not_placed.allowed pay.clerk.not_paid.refused pay.clerk.placed.refused
                    sort.clerk.retail.not_wholesale.allowed sort.clerk.not_retail.refused sort.clerk.wholesale.refused
                    check.clerk.paid.order_paid.allowed check.clerk.not_paid.refused check.clerk.order_not_paid.refused
                    settle.clerk.paid.retail.allowed settle.clerk.not_retail.refused], all(book),
                 "a placed order and a wholesale one can be; an order that is not paid cannot be settled from :paid"
    assert_equal ":clerk may not when :order is :placed", said(book, "pay.clerk.placed.refused")
    assert_equal ":clerk may not when :order is :wholesale", said(book, "sort.clerk.wholesale.refused")
    assert_equal ":clerk may when :order is :paid", said(book, "check.clerk.paid.order_paid.allowed"),
                 "the same part twice stands once"
  end

  def test_a_never_left_to_a_reading
    book = tiny(BASE, <<~RUBY)
      action :post, "to post", creates: :message, by: :member do
        never if: "the file is too large"
        never if: "the room is muted"
      end
    RUBY
    assert_equal %w[post.member.allowed post.member.outside.refused post.administrator.allowed
                    post.administrator.outside.refused], all(book, :post)
    assert_equal ":member may; they belong to :room (they have :membership); unless a never left to a reading " \
                 "holds: #{at(2)}, #{at(3)}", said(book, "post.member.allowed")
    text = book.cases(:post)
    assert_includes flat(text), "4 cases: 2 allowed (2 of them under a never left to a reading), 2 refused."
    assert_includes flat(text),
                    ":post — never if: \"the file is too large\": a condition written as a sentence (#{at(2)})"
    assert_includes flat(text), ":post — never if: \"the room is muted\": a condition written as a sentence (#{at(3)})"
  end

  def test_what_this_version_leaves_to_a_reading
    book = tiny(BASE, <<~RUBY)
      action :write, "to write", creates: :note, by: :member, unless: [:published, :quiet]
      action :file, "to file", changes: :note, by: :member, if: { user: [:active, :gone] }
      action :send_big, "to send a big file", on: :note, by: :member, if: :cap
    RUBY
    { write: "unless: a list (all at once)", file: "a condition on another thing with a list or with several pairs",
      send_big: "a setting whose default is not true or false" }.each do |action, why|
      assert_equal [], all(book, action)
      assert_includes flat(book.cases(action)), ":#{action} (:member, :administrator) — #{why}"
    end
  end

  # The searches for one who at one action look at a fixed number of worlds, the things with the fewest values left by
  # the lines that name them alone first: past them, one reading at once.
  def test_too_many_conditions_are_not_tried_one_by_one
    features = lambda do |count, size|
      (1..count).map { |i| "states :f#{i}, \"feature #{i}\", #{(1..size).map { "f#{i}v#{it}: \"v\"" }.join(", ")}" }
    end
    # allow if: :p; a never on each of so many pairs of flags; and nevers that lead from :p through :q1 and :q2 back
    # to not :p, so that the nevers together hold wherever :p does, which only a search through the pairs finds out
    chained = lambda do |pairs|
      tiny(<<~RUBY, "")
        product :shop, "a shop"
        actor :clerk, "a clerk"
        define :box, "a box" do
        #{[:p, *(1..pairs).flat_map { [:"a#{it}", :"b#{it}"] }, :q1, :q2].map { "  flag :#{it}, \"#{it}\"" }.join("\n")}
        end
        action :move, "to move a box on", changes: :box do
          allow :clerk, if: :p
        #{(1..pairs).map { "  never if: [:a#{it}, :b#{it}]" }.join("\n")}
          never if: :p, unless: :q1
          never if: :q1, unless: :q2
          never if: [:q2, :p]
        end
      RUBY
    end
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    eight = chained.(8).cases   # 92,000 worlds
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, :<, 1
    assert_includes flat(eight), ":move (:clerk) — too many conditions to tell which can hold together"
    seven = flat(chained.(7).cases)   # 30,750 worlds
    assert_includes seven, "main.rb:32 and main.rb:33 together hold whenever this possibility does (main.rb:23)",
                    "seven pairs are still worked out"
    refute_includes seven, "too many conditions"
    # one allow line for the first value of each feature but the last, and one for every value of the last one
    covered = box(features.(9, 5), [*(1..8).map { "if: :f#{it}v1" }, *(1..5).map { "if: :f9v#{it}" }])
    assert_equal [*(1..8).map { "open_box.clerk.f#{it}v1.allowed" }, *(1..5).map { "open_box.clerk.f9v#{it}.allowed" }],
                 all(covered), "where none of the lines holds, the last feature is left no value: it is tried first"
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    twenty = TWENTY.then { box(*it) }
    twenty.cases
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, :<, 1
    assert_equal [*(1..20).map { "open_box.clerk.f#{it}.allowed" }, "open_box.clerk.otherwise.refused"], all(twenty),
                 "twenty conditions that are true or false, a line each, are worked out at once"
    six = box([*features.(6, 10), 'flag :held, "held"'],
              [*(1..6).map { "if: :f#{it}v1" }, "if: :held", "unless: :held"])
    assert_equal [*(1..6).map { "open_box.clerk.f#{it}v1.allowed" }, "open_box.clerk.held.allowed",
                  "open_box.clerk.not_held.allowed"], all(six),
                 "the flag, of two values, is tried first: it holds or not, so there is no otherwise, at once"
    twelve = box((1..12).map { "flag :f#{it}, \"flag #{it}\"" }, ["if: [#{(1..12).map { ":f#{it}" }.join(", ")}]"])
    assert_equal ["open_box.clerk.#{(1..12).map { "f#{it}" }.join(".")}.allowed",
                  *(1..12).map { "open_box.clerk.not_f#{it}.refused" }], all(twelve)
    pairs = tiny(<<~RUBY, "")
      product :p, "a product"
      actor :clerk, "a clerk"
      define :box, "a box" do
        states :s1, :s2, :s3
      #{(1..18).map { "  flag :f#{it}, \"flag #{it}\"" }.join("\n")}
      end
      action :move, "to move a box on", changes: :box, from: [:s1, :s2], to: :s3 do
      #{(1..17).step(2).map { "  allow :clerk, if: [:f#{it}, :f#{it + 1}]" }.join("\n")}
        allow :clerk, if: :s1
        allow :clerk, if: :s2
      end
    RUBY
    assert_equal [*(1..17).step(2).map { "move.clerk.f#{it}.f#{it + 1}.allowed" }, "move.clerk.s1.allowed",
                  "move.clerk.s2.allowed"], all(pairs),
                 "from: and the lines of :s1 and :s2 leave the state no value where none holds: it goes first, so no " \
                 "otherwise, at once"
    # 29 of 30 states under from:, two lines, five pairs of flags and a chain of nevers from :p back to not :p: the
    # state, of 29 values left, goes last, and the search through the flags ends long before it
    lost = tiny(<<~RUBY, "")
      product :shop, "a product"
      actor :clerk, "a clerk"
      define :box, "a box" do
        states #{(1..30).map { ":s#{it}" }.join(", ")}
      #{%w[p z a1 b1 a2 b2 a3 b3 a4 b4 a5 b5 q1 q2 q3].map { "  flag :#{it}, \"#{it}\"" }.join("\n")}
      end
      action :move, "to move a box on", changes: :box, from: [#{(1..29).map { ":s#{it}" }.join(", ")}], to: :s30 do
        allow :clerk, if: :p
        allow :clerk, if: :z
      #{(1..5).map { "  never if: [:a#{it}, :b#{it}]" }.join("\n")}
        never if: :p, unless: :q1
        never if: :q1, unless: :q2
        never if: :q2, unless: :q3
        never if: [:q3, :p]
      end
    RUBY
    assert_equal ["move.clerk.z.allowed", "move.clerk.otherwise.refused",
                  *(1..5).map { "move.clerk.z.a#{it}.b#{it}.refused" },
                  *%w[z.p.not_q1 z.q1.not_q2 z.q2.not_q3 z.q3.p].map { "move.clerk.#{it}.refused" }], all(lost)
    assert_includes flat(lost.cases), "together hold whenever this possibility does (main.rb:22)"
  end

  # How far an action stands, from the scenarios that use it, in every view.

  def test_the_standing_of_an_action
    book = tiny(BASE, <<~RUBY)
      action :post, "to post", creates: :message, by: :member
      action :mark, "to mark", on: :message, by: :member
      action :quote, "to quote", on: :message, by: :member
      action :pin, "to pin", on: :message, by: :member
      scenario :talk, :member, "to talk" do
        step :member, :post
      end
      scenario :pinning, :member, "to pin", status: :in_progress do
        step :member, :pin
      end
      scenario :quoting, :member, "to quote", status: :draft do
        step :member, :quote
        step :member, :post
      end
      journey :day, :member, "a day", through: [:quoting, :pinning]
    RUBY
    assert_equal %i[done in_progress draft none], %i[post pin quote mark].map { book.standing(it) }
    whole = book.cases
    assert_includes whole, "\nOf scenarios in progress: 4 cases, from 1 action.\nOf drafts only: 4 cases, from " \
                           "1 action.\nOf no scenario: 4 cases, from 1 action.\n", "in this order, whatever the spec's"
    assert_match(/^:pin — .*\n    of scenarios in progress\n  pin\./, whole)
    assert_match(/^:quote — .*\n    of drafts only: do not build them and do not test them\n  quote\./, whole)
    assert_includes whole, "    of no scenario: stated as fact, and none vouches for it (gap: An action outside the " \
                           "scenarios)\n  mark."
    draft = book.cases(:quoting)
    assert_includes draft, "status: :draft — not agreed with the owner yet"
    assert_match(/^:post — to post; creates :message   \(main\.rb:\d+\)\n  post\.member\.allowed/, draft,
                 "a draft that uses an action of a done scenario: that action is expected today")
    day = book.cases(:day)
    assert_includes day, "  through: 1. :quoting (status: :draft), 2. :pinning (status: :in_progress)"
    assert_equal %w[quote post pin], day.scan(/^:(\w+) — /).flatten
  end

  # The names of the cases.

  def test_names_that_cannot_be_used
    source = <<~RUBY
      product :p, "a product"
      actor :clerk, "a clerk"
      actor :"a.b", "an actor with a dot"
      define :thing, "a thing"
      place :office, "an office" do
        accessed_by :clerk, through: :pass
        states :outside, :inside
        flag :not_inside, "not inside"
        flag :user_active, "named like another thing's value"
      end
      define :pass, "a pass", in: :office, of: :clerk
      actor :user, "a user" do
        states :active, :gone
      end
      action :visit, "to visit", reads: :office do
        allow :clerk, unless: :inside
        allow :clerk, if: :not_inside
        allow :clerk, if: :user_active
        allow :clerk, if: { user: :active }
      end
      action :wait, "to wait", reads: :office, by: :clerk, if: :outside
      action :poke, "to poke", on: :thing, by: [:clerk, :"a.b"]
    RUBY
    book = tiny(source, "")
    assert_equal %w[visit.clerk.otherwise.refused visit.clerk.outside.refused wait.clerk.not_outside.refused
                    poke.clerk.allowed], all(book)
    text = flat(book.cases)
    assert_includes book.cases, "\nNames that cannot be used: 4.\n\n"
    assert_includes text, "Names that cannot be used (4): no case stands under them until they are renamed."
    ["in :visit, not_inside would stand for “:office is not :inside (it is :outside)” and “:office is :not_inside”; " \
     "rename :not_inside (2 cases) (main.rb:16, main.rb:17)",
     "in :visit, user_active would stand for “:office is :user_active” and “:user is :active”; rename :user_active " \
     "(2 cases) (main.rb:18, main.rb:19)",
     "in :wait, outside would stand for “:office is :outside” and “they do not belong to :office”; rename :outside " \
     "(2 cases) (main.rb:21)",
     ":a.b — an actor (main.rb:3): only letters, digits and _ can stand in the name of a case; rename it (3 cases)"]
      .each { assert_includes text, it }
    assert_includes text, ":visit — to visit; reads :office (main.rb:15) of no scenario: stated as fact, and none " \
                          "vouches for it (gap: An action outside the scenarios) its allowed case stands under a " \
                          "name that cannot be used (see the end)"
    assert_equal all(book).uniq, all(book), "never two cases under one name"
    Dir.mktmpdir("vademecum-cases") do |dir|
      File.write(File.join(dir, "main.rb"), source)
      assert_equal [0, ""], ask(CASES, dir).values_at(0, 2), "names that cannot be used are no error"
    end
    one = tiny(<<~RUBY, "")
      product :p, "a product"
      actor :clerk, "a clerk"
      actor :boss, "a boss"
      define :ticket, "a ticket" do
        states :open, :closed
        flag :not_open, "named like a state that does not hold"
      end
      action :sign, "to sign a ticket", changes: :ticket do
        allow :boss, if: :not_open
        allow :clerk, if: :open
      end
      action :close?, "to close a ticket", changes: :ticket, by: :clerk
    RUBY
    assert_equal %w[sign.boss.not_not_open.refused sign.clerk.open.allowed], all(one)
    assert_includes one.cases, "scenarios)\n    for :boss, the allowed case stands under a name that cannot be used " \
                               "(see the end)\n  sign.boss.not_not_open.refused"
    assert_includes one.cases, "scenarios)\n    no case: its cases stand under names that cannot be used (see the " \
                               "end)\n\n", "an action whose every case is set aside"
  end

  def test_two_names_that_read_like_verdicts
    book = tiny(<<~RUBY, "")
      product :p, "a product"
      actor :allowed, "an actor named like a verdict"
      define :form, "a form" do
        states :refused, :accepted
      end
      action :file, "to file a form", changes: :form, by: :allowed, if: :refused
    RUBY
    assert_equal %w[file.allowed.refused.allowed file.allowed.not_refused.refused], all(book),
                 "the who and the verdict stand in places of their own, so the name still reads"
  end

  def test_the_shape_and_width_of_the_lines_and_the_same_output_twice
    [*BOOKS.values, box(*TWENTY)].each do |book|
      text = book.cases
      named = text.lines(chomp: true).select { it.match?(/\A  [\p{L}\p{N}_]+\./) }
      assert_equal all(book), named.map { it[NAME, 1] }, "every case line starts with its name, and no other line does"
      assert_equal text, book.cases
      wide = text.lines(chomp: true).reject { it.size <= WIDE || it.match?(/\A  \S+\z/) }
      assert_empty wide, "only a row that is a bare name may run past #{WIDE}"
      refute_match(/ $/, text)
      refute_match(/\S \(\w+\.rb:\d+/, text, "where it is said stands after three spaces or on rows of its own")
    end
    BOOKS.each_value { assert_equal it.cases, Vademecum.load(File.dirname(it.files.first)).cases }
    assert_includes box(*TWENTY).cases, "      :f18; :box is :f19; :box is :f20\n      (main.rb:26, main.rb:27, " \
                                        "main.rb:28, main.rb:29, main.rb:30, main.rb:31, main.rb:32,\n      " \
                                        "main.rb:33,", "a list of places wider than a row breaks between two of them"
  end

  # The questions near an action, with the commands that list them.

  def test_the_questions_near_an_action
    book = tiny(BASE, <<~RUBY)
      action :post, "to post", creates: :message, by: :member
      action :ping, "to ping a room", on: :message, by: [:member, :bot], if: :quiet
      question "May a bot post?", about: :bot
      question "May a member post twice in a row?", about: :post
      question "How long may a message be?", about: :message
      question "Who turns quiet hours on?", about: :quiet
      scenario :talk, :member, "to talk" do
        step :member, :post
        step :member, :ping
      end
    RUBY
    assert_includes book.cases(:post), "    question about this name: May a member post twice in a row?   " \
                                       "(#{at(4)})\n    1 question about :message (what it acts on, a condition or " \
                                       "who acts):\n      vademecum about message\n"
    assert_includes book.cases(:talk), "    3 questions about what it acts on, its conditions or who acts (1 about " \
                                       ":message, 1 about :bot,\n      1 about :quiet):\n      vademecum about " \
                                       "message; vademecum about bot; vademecum about quiet\n",
                    "a who that takes no step, and a setting in if:, each with its command"
    refute_includes book.cases(:talk), "vademecum scenario"
    assert_includes BOOKS["campfire"].cases, "    3 questions about what it acts on, its conditions or who acts " \
                                             "(2 about :membership,\n      1 about :involvement):\n"
  end

  # What the command answers.

  def test_the_command
    dir = File.join(ROOT, "examples", "accounting")
    assert_equal [0, "#{BOOKS["accounting"].cases(:get_paid)}\n", ""], ask(CASES, "get_paid", dir)
    code, out, err = ask(CASES, "payment_reported", dir)
    assert_equal [64, ""], [code, out]
    assert_includes err, ":payment_reported is an event (accounting.rb:43), not a scenario, a journey or an action: " \
                         "it happens by itself, without anybody's action"
    _, _, err = ask(CASES, "invoice", dir)
    assert_includes err, ":invoice is a thing (accounting.rb:31), not a scenario"
    assert_includes ask(CASES, "accounting", dir)[2], ":accounting is the product ("
    assert_includes ask(CASES, "owner", dir)[2], ":owner is an actor ("
    assert_includes ask(CASES, "draft", dir)[2], ":draft is a state in :invoice ("
    code, _, err = ask(CASES, "get_payed", dir)
    assert_equal 2, code
    assert_includes err, "Did you mean :get_paid?"
    assert_includes err, "Do not guess"
  end

  def test_a_scenario_without_an_action
    campfire = File.join(ROOT, "examples", "campfire")
    code, out, = ask(CASES, "back_in_by_operator", campfire)
    assert_equal 0, code
    assert_equal <<~TEXT, out
      Permission cases of :back_in_by_operator — scenario (identity.rb:111): 0, because none of its steps
          uses an action: each one is outside the system.
    TEXT
    assert out.lines.all? { it.chomp.size <= WIDE }
  end

  def test_nobody_acts
    book = tiny(%(product :p, "a product"\n), "")
    assert_equal "Permission cases of :p: 0 cases from 0 actions: 0 allowed, 0 refused. Left to a reading: 0.",
                 book.cases.lines.first.chomp
  end

  private
    def tiny(base, extra)
      Dir.mktmpdir("vademecum-cases") do |dir|
        File.write(File.join(dir, "main.rb"), base + extra)
        Vademecum.load(dir)
      end
    end

    # A box with these lines inside it, and one allow line for :clerk with each of these conditions.
    def box(inside, conditions)
      tiny(<<~RUBY, "")
        product :p, "a product"
        actor :clerk, "a clerk"
        define :box, "a box" do
        #{inside.map { "  #{it}" }.join("\n")}
        end
        action :open_box, "to open a box", changes: :box do
        #{conditions.map { "  allow :clerk, #{it}" }.join("\n")}
        end
      RUBY
    end

    def flat(text) = text.split.join(" ")   # its lines joined, as a sentence that wraps reads
    def at(line) = "main.rb:#{BASE.lines.size + line}"   # the line of the statement this far into a small spec
    def names(action, rest) = rest.map { "#{action}.#{it}" }

    # The names of the cases of the whole spec, or of one scenario, journey or action, in order.
    def all(book, name = nil)
      line = name && book.intro(name)
      doings = if line.nil? then book.lines(:action)
               elsif line.word == :action then [line]
               else book.doings_of(line)
               end
      doings.flat_map { book.permission(it).cases }.map(&:name)
    end

    def kase(book, name) = book.lines(:action).flat_map { book.permission(it).cases }.find { it.name == name }

    # The words of a case, with "   (file:line)" when it comes from lines other than its action's. The tests of the
    # examples compare what is printed instead.
    def said(book, name)
      found = kase(book, name) or flunk "no case #{name}"
      at = found.lines.all? { it.equal?(book.intro(found.action)) } ? "" : "   (#{found.lines.map(&:at).join(", ")})"
      "#{found.words}#{at}"
    end

    def ask(*args)
      out, err = StringIO.new, StringIO.new
      [Vademecum::CommandLine.run(args, here: ROOT, out:, err:), out.string, err.string]
    end
end
