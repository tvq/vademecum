# frozen_string_literal: true

module Vademecum
  # What a spec says in values that JSON has: a name as a string, a sentence as it is written, and anything else as an
  # object that says what it is. Each is mapped here by hand: JSON would write whatever it does not know as its to_s.
  module Plain
    # How many lists or hashes stand in one another in a value that is written out. What is deeper is cut, so that
    # a document stays within the 100 levels that readers of JSON commonly take.
    DEPTH = 20
    ADDRESS = /(?<=[\w>]):0x\h{8,16}(?=[\s>(:])/   # in what Ruby shows for an object: #<Object:0x000078b1c2f0a1b8>

    # Text as UTF-8, which JSON is: a byte that is none, or a letter that has none, becomes U+FFFD. A string of bytes,
    # or in an encoding that Ruby does not translate, is read as UTF-8.
    def self.text(string)
      return if string.nil?

      utf8 = Encoding::UTF_8
      read = begin
        string.encode(utf8, invalid: :replace, undef: :replace) unless string.encoding == Encoding::BINARY
      rescue EncodingError
        nil
      end
      (read || string.dup.force_encoding(utf8)).scrub
    end

    # What Ruby itself shows for something that is no text: what the block returns, without the addresses of objects in
    # memory, which are others on every run. An object may refuse, and a list may be too deep for Ruby; then only what
    # it is.
    def self.shown(given)
      text(yield.to_s).gsub(ADDRESS, "")
    rescue StandardError, ScriptError, SystemStackError, SystemExit   # as when a file of the spec is read
      kind(given)
    end

    def self.kind(given) = "#<#{Kernel.instance_method(:class).bind_call(given)}>".gsub(ADDRESS, "")

    # Does an object show itself as any object does, by its class and its address?
    def self.faceless?(given) = Kernel.instance_method(:method).bind_call(given, :inspect).owner == Kernel

    def self.name(value)
      case value
      when nil, Symbol, String then text(value&.to_s)
      else shown(value) { value.to_s }
      end
    end
    def self.names(value) = Vademecum.list(value).map { name(it) }

    # The conditions under if: or unless:, one term each; all of them hold at once, also those of one { … }. The block
    # says what a name is, { sort:, entity: }, given the name and, inside { … }, whose it is. The loader refuses
    # anything else, so there is no other form.
    def self.terms(value)
      Vademecum.list(value).flat_map do |condition|
        case condition
        when Symbol then [{ name: name(condition), **yield(condition, nil) }]
        when String then [{ text: text(condition) }]
        when Hash
          condition.map do |other, is|
            { entity: name(other),
              values: Vademecum.list(is).map { { name: name(it), sort: yield(it, other)[:sort] } } }
          end
        end
      end
    end

    # A value the spec is free to choose: an amount, a default, an input of an example. An object in it is always a tag,
    # with one key that says what the value is: rational, name, hash or ruby. around are the lists and hashes
    # it stands in: one that stands in itself, or too deep, is shown as Ruby shows a list within itself.
    def self.value(given, around = [])
      case given
      when nil, true, false, Integer then given
      when String   then text(given)
      when Float    then given.finite? ? given : { ruby: given.inspect }   # JSON has no infinity
      when Rational then { rational: [given.numerator, given.denominator] }
      when Symbol   then { name: name(given) }
      when Array, Hash
        if around.size == DEPTH || around.any? { it.equal?(given) } then { ruby: given.is_a?(Hash) ? "{...}" : "[...]" }
        elsif given.is_a?(Hash) then { hash: given.map { |pair| pair.map { value(it, [*around, given]) } } }
        else given.map { value(it, [*around, given]) }
        end
      else
        { ruby: if Vademecum.range?(given) then Vademecum.literal(given)
                else shown(given) { faceless?(given) ? kind(given) : given.inspect }
                end }
      end
    end
  end

  class Book
    # The whole spec as one JSON document, for other programs to read. json is required here, where it is used, so that
    # no other answer waits for it. found is what a walk over the project's tests found (Tests.walk).
    def data(found = Tests.none)
      require "json"
      JSON.pretty_generate(Records.new(self, found).to_h)
    end
  end

  # The records of the document. They are named with the words of the vocabulary; what they say beyond the statements
  # is asked of the Book, where the answers in prose take it too. Every key of a record is always there: a list may be
  # empty, a single value nil.
  class Records
    FORMAT = 1   # of the document: it changes when a key goes away or comes to mean something else

    def initialize(book, found = Tests.none) = (@book, @found = book, found)

    def to_h
      { format: FORMAT, vademecum: VERSION, product: named(all(:product).first),
        areas: all(:area).map { named(it) }, actors: all(:actor).map { actor(it) },
        externals: all(:external).map { named(it) }, entities: all(:place, :define).map { entity(it) },
        actions: all(:action).map { action(it) }, events: all(:event).map { doing(it) },
        scenarios: all(:scenario).map { scenario(it) }, journeys: all(:journey).map { journey(it) },
        rules: all(:rule).map { rule(it) }, limits: all(:limit).map { limit(it) },
        settings: all(:setting).map { setting(it) }, questions: all(:question).map { question(it) },
        status:, gaps: @book.gap_kinds.map { gaps(it) }, covered: }
    end

    # Where a statement stands: its file below the directory of the spec, and its lines there.
    def position(line) = { file: line.below, line: line.line, last_line: line.last_line }

    private
      def all(*words) = @book.lines(*words)

      # The record of a statement: what is its own, then what every statement may say, and where it stands.
      def record(line, **own) = { **own, **reasons(line), area: Plain.name(line.area), at: position(line) }
      def reasons(line) = { because: Plain.value(line.opts[:because]), about: Plain.names(line.opts[:about]) }
      def named(line, **own) = record(line, name: Plain.name(line.name), text: Plain.text(line.text), **own)

      def inner(line, *words) = words.flat_map { @book.inner(line, it) }

      def actor(line)
        named(line, roles: inner(line, :role).map { named(it, is: Plain.name(it.opts[:is])) }, **being(line))
      end

      # place is where it lives, climbing in:; nil for one that lives nowhere, also for a place, which is not its own.
      def entity(line)
        place = line.opts[:in]&.then { @book.place_of(it) }
        named(line, word: Plain.name(line.word), in: Plain.names(line.opts[:in]), of: Plain.names(line.opts[:of]),
                    place: Plain.name(place), place_area: (Plain.name(@book.intro(place).area) if place),
                    accessed_by: inner(line, :accessed_by).map { door(it) },
                    kinds: inner(line, :kinds).flat_map do |kinds|
                      kinds.args.map { value(kinds, it, at: position(kinds)) }
                    end,
                    **being(line))
      end

      def door(line) = record(line, who: Plain.names(line.args), through: Plain.name(line.opts[:through]))

      # What an actor, a place and a thing may all say of themselves, and what moves and touches them.
      def being(line)
        life, features = inner(line, :states).partition { @book.life?(it) }
        { links: @book.inner(line).select { %i[one many].include?(it.word) }.map { link(it) },
          states: life.flat_map { |states| listed(states, at: position(states)) },
          starts_as: inner(line, :starts_as).map do
            record(it, value: Plain.name(it.name), **conditions(it, line.name))
          end,
          features: features.map { named(it, values: listed(it)) }, flags: inner(line, :flag).map { named(it) },
          **life(line), created_as: @book.created_as(line).map { |value, maker| created(value, maker) },
          moves: @book.moves_of(line).map { moved(it) },
          touching: CRUD.to_h { |verb| [verb, @book.touching(verb, line.name).map { touch(it) }] },
          holds: @book.held_by(line.name).map do
            { word: Plain.name(it.word), name: Plain.name(it.name), at: position(it) }
          end,
          linked: @book.linked_to(line.name).map { linked(it) } }
      end

      # Where the life may start, the initial state first, and the states that nothing leads to, as its drawing has
      # them.
      def life(line)
        life = @book.life_of(line)
        { starts: Plain.names(life&.starts), lost: Plain.names(life&.lost) }
      end

      def created(value, maker) = { value: Plain.name(value), action: Plain.name(maker.name), at: position(maker) }

      # A one or a many of another entity that leads to this one.
      def linked(line)
        { entity: Plain.name(line.within.name), word: Plain.name(line.word), name: Plain.name(line.name),
          at: position(line) }
      end

      # target is the entity it leads to: that under is:, or the one a bare name names; nil for information.
      def link(line)
        target = @book.target(line)
        named(line, word: Plain.name(line.word), is: Plain.name(line.opts[:is]), target: Plain.name(target),
                    optional: line.opts[:optional] == true, sort: Plain.name(@book.link_sort(line)))
      end

      # The values of a life or of a feature; initial is the one it starts as when no condition says otherwise.
      def listed(states, **own)
        @book.listed(states).map { value(states, it, initial: it == @book.initial(states), **own) }
      end

      # A value that a kinds or states line lists, with the sentence it has there or nil, and why the line says so.
      def value(line, name, **own)
        { name: Plain.name(name), text: Plain.text(line.sentences[name]), **reasons(line), **own }
      end

      def moved(move)
        line, doing = move.line, @book.doing_of(move.line)
        record(line, from: Plain.names(move.from), to: Plain.names(move.to),
                     moved_by: { word: Plain.name(doing.word), name: Plain.name(doing.name) },
                     said_by: Plain.name(line.word), **conditions(line, @book.thing_of(doing)))
      end

      def touch(line)
        doing = @book.doing_of(line)
        { word: Plain.name(doing.word), name: Plain.name(doing.name), said_by: Plain.name(line.word),
          at: position(line) }
      end

      def scenario(line)
        steps = @book.inner(line, :step).each.with_index(1).map { |step, number| step(step, number) }
        named(line, hero: Plain.name(line.args[1]), status: mark(line), steps:,
                    **way(line))
      end

      def mark(scenario) = Plain.name(@book.standing_of(scenario))

      # Where a scenario or a journey goes, and what stands along it.
      def way(line)
        @book.along(line) => { events:, rules:, questions: }
        { areas: Plain.names(@book.areas_of(line)),
          along: { events: events.map { Plain.name(it.name) }, rules: rules.map { Plain.name(it.name) },
                   questions: questions.map { question(it) } } }
      end

      # action is nil for a step outside the system: its text says what happens. allow and never are records of the
      # action, those that apply at this step.
      def step(line, number)
        doing = @book.taken(line)
        thing = doing && @book.thing_of(doing)
        record(line, number:, who: Plain.name(line.args[0]), action: Plain.name(doing&.name),
                     text: Plain.text(line.text), if: terms(line.opts[:if], thing),
                     allow: @book.permits_at(line).map { possibility(it, doing) },
                     never: @book.nevers_at(line).map { barred(it, thing) },
                     effects: @book.follows(line).map { effect(it, thing) })
      end

      def journey(line)
        named(line, hero: Plain.name(line.args[1]), through: Plain.names(line.opts[:through]), **way(line))
      end

      # What an action and an event both say. The effects are all of them, those said in other areas too.
      def doing(line, **own)
        named(line, word: Plain.name(line.word), touches: Plain.name(@book.crud_of(line)),
                    entity: Plain.name(@book.thing_of(line)), from: Plain.names(line.opts[:from]),
                    to: Plain.names(line.opts[:to]), via: Plain.name(line.opts[:via]), **own,
                    effects: @book.effects(line).map { effect(it, @book.thing_of(line)) })
      end

      # by, if, unless and also_outside are the header as it is written; allow is every possibility, that of the header
      # too, so that who may is read in one place.
      def action(line)
        thing = @book.thing_of(line)
        doing(line, by: Plain.names(line.opts[:by]), **conditions(line, thing),
                    also_outside: line.opts[:also_outside] == true, gate: Plain.name(@book.gate(line)),
                    allow: @book.permits(line).map { possibility(it, line) },
                    never: @book.nevers(line).map { barred(it, thing) })
      end

      def barred(permit, thing) = record(permit.line, **conditions(permit.line, thing))

      # heirs are the roles that get it without being named: the roles of a named actor, and those that are also
      # a named role (is:). bare: it has no condition of its own, a "yes" of the table of who may do what. always: the
      # prose says "no conditions" for it.
      def possibility(permit, action)
        heirs = permit.who.flat_map { @book.heirs(it) }.uniq - permit.who
        record(permit.line, who: Plain.names(permit.who), heirs: Plain.names(heirs),
                            **conditions(permit.line, @book.thing_of(action)), also_outside: permit.also_outside,
                            bare: permit.bare?, always: @book.always?(permit, action))
      end

      # touches and entity are nil when the effect names no thing that it touches. Its conditions are about the thing of
      # the action or event it follows.
      def effect(line, thing)
        record(line, text: Plain.text(line.text), touches: Plain.name(@book.crud_of(line)),
                     entity: Plain.name(@book.thing_of(line)),
                     **%i[to sets clears].to_h { [it, Plain.names(line.opts[it])] }, via: Plain.name(line.opts[:via]),
                     **conditions(line, thing), only: Plain.names(line.opts[:only]))
      end

      # The conditions of a line, which are about this thing.
      def conditions(line, thing) = %i[if unless].to_h { [it, terms(line.opts[it], thing)] }

      def terms(value, thing)
        Plain.terms(value) { |name, other| @book.sense(name, other || thing).to_h.transform_values { Plain.name(it) } }
      end

      def rule(line)
        named(line, source: (Plain.shown(line.opts[:source]) { @book.source(line) } if line.opts[:source]),
                    formulas: inner(line, :formula).map { record(it, text: Plain.text(it.code).strip) },
                    examples: inner(line, :example).map { example(it) })
      end

      def example(line)
        given = line.opts.except(:gives, :because, :about)
        record(line, inputs: given.to_h { |name, value| [Plain.name(name), Plain.value(value)] },
                     gives: Plain.value(line.opts[:gives]))
      end

      def limit(line)
        amount, unit = line.args[2..]
        per, time = line.opts[:per]
        named(line, amount: Plain.value(amount), unit: Plain.name(unit),
                    per: ({ amount: Plain.value(per), unit: Plain.name(time) } if time))
      end

      # default is nil also when the spec says nothing of it: default_stated tells the two apart.
      def setting(line)
        named(line, by: Plain.names(line.opts[:by]), default: Plain.value(line.opts[:default]),
                    default_stated: line.opts.key?(:default))
      end

      def question(line)
        record(line, text: Plain.text(line.text), recommended: Plain.text(line.opts[:recommended]),
                     assumed: Plain.text(line.opts[:assumed]))
      end

      # What waits, in the order of status: questions are those without assumed:. Each names the marked scenarios it
      # stands along the way of, and each marked scenario carries the questions along its way.
      def status
        @book.waits => { progress:, drafts:, assumed:, questions: }
        { assumed: assumed.map { asked(it) }, questions: questions.map { asked(it) },
          in_progress: progress.map { marked(it) }, drafts: drafts.map { marked(it) } }
      end

      def asked(waiting)
        { **question(waiting.line), in_progress: Plain.names(waiting.progress), drafts: Plain.names(waiting.drafts) }
      end

      def marked(story)
        line = story.line
        { name: Plain.name(line.name), hero: Plain.name(line.args[1]), text: Plain.text(line.text),
          questions: story.questions.map { question(it) }, at: position(line) }
      end

      # One kind of gap, also when nothing of it was found.
      def gaps(kind)
        found = kind.found.map do |gap|
          { name: Plain.name(gap.name), detail: Plain.text(gap.detail),
            questions: @book.asked(gap).map { question(it) }, at: position(gap.line) }
        end
        { kind: Plain.name(kind.kind), label: kind.label, found: }
      end

      # What the test files name. Places here (named_at, not_read) are below the current directory, not below that
      # of the spec.
      def covered
        facts = @book.coverage(@found)
        away  = @found.away&.then { { given: it.given, why: Plain.name(it.why), instead: it.instead } }
        { looked: @found.looked, read: @found.read, alone: @found.alone, away:,
          not_read: [:document, *Book::UNREAD.keys].to_h { [it, @found.passed.fetch(it, [])] },
          scenarios: facts.scenarios.map { sought(it) }, actions: facts.actions.map { tried(it) },
          strangers: { scenarios: facts.strangers.map { stranger(it) }, cases: facts.twisted.map { twisted(it) } },
          nameless: { readings: facts.readings, unusable: facts.unusable } }
      end

      def named_at(markers) = markers.map { { file: it.file, line: it.line } }

      # usable: its name can stand in the marker scenario :NAME.
      def sought(scenario)
        line = scenario.line
        { name: Plain.name(line.name), status: mark(line), usable: scenario.usable,
          named_at: named_at(scenario.markers), at: position(line) }
      end

      # readings and unusable count the cases of the action that have no name a test could carry.
      def tried(action)
        cases = action.cases.map do |one|
          { name: Plain.name(one.name), who: Plain.name(one.who), allowed: one.allowed,
            named_at: named_at(action.markers.fetch(one.name, [])) }
        end
        { name: Plain.name(action.name), standing: Plain.name(action.standing),
          held_by: action.questions.map { { text: Plain.text(it.text), at: position(it) } }, cases:,
          readings: action.readings, unusable: action.unusable, at: position(action.perm.doing) }
      end

      # known is what else in the spec has the name; near, a scenario that may be meant.
      def stranger(found)
        known = found.known&.then do
          { sort: Plain.name(it.sort), entity: Plain.name(it.entity), at: position(it.line) }
        end
        { name: Plain.name(found.name), known:, near: Plain.name(found.near), named_at: named_at(found.markers) }
      end

      # instead is the case with the other verdict, when the spec has that one.
      def twisted(found)
        { name: found.name, action: found.action, instead: found.twin, named_at: named_at(found.markers) }
      end
  end
end
