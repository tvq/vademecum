# frozen_string_literal: true

module Vademecum
  # What a spec says in values that JSON has: a name as a string, a sentence as it is written, and anything else as an
  # object that says what it is. Each is mapped here by hand: JSON would write whatever it does not know as its to_s.
  module Plain
    def self.name(value)  = value&.to_s
    def self.names(value) = Vademecum.list(value).map(&:to_s)

    # The conditions under if: or unless:, one term each; all of them hold at once, also those of one { … }. The block
    # says what a name is: { sort:, entity: }.
    def self.terms(value)
      Vademecum.list(value).flat_map do |condition|
        case condition
        when Symbol then [{ name: condition.to_s, **yield(condition) }]
        when Hash   then condition.map { |other, is| { entity: other.to_s, values: names(is) } }
        else [{ text: condition }]
        end
      end
    end

    # A value the spec is free to choose: an amount, a default, an input of an example.
    def self.value(given)
      case given
      when nil, true, false, Integer, String then given
      when Float    then given.finite? ? given : { ruby: given.inspect }   # JSON has no infinity
      when Rational then { rational: [given.numerator, given.denominator] }
      when Symbol   then { name: given.to_s }
      when Array    then given.map { value(it) }
      when Hash     then given.to_h { |key, held| [key.to_s, value(held)] }
      else { ruby: given.inspect }
      end
    end
  end

  class Book
    # The whole spec as one JSON document, for other programs to read. json is required here, where it is used, so that
    # no other answer waits for it.
    def data
      require "json"
      JSON.pretty_generate(Records.new(self).to_h)
    end
  end

  # The records of the document. They are named with the words of the vocabulary; what they say beyond the statements
  # is asked of the Book, where the answers in prose take it too. Every key of a record is always there: a list may be
  # empty, a single value nil.
  class Records
    FORMAT = 1   # of the document: it changes when a key goes away or comes to mean something else

    def initialize(book) = @book = book

    def to_h
      { format: FORMAT, vademecum: VERSION, product: named(all(:product).first),
        areas: all(:area).map { named(it) }, actors: all(:actor).map { actor(it) },
        externals: all(:external).map { named(it) }, entities: [],
        actions: all(:action).map { action(it) }, events: all(:event).map { doing(it) },
        scenarios: all(:scenario).map { scenario(it) }, journeys: all(:journey).map { journey(it) },
        rules: [], limits: [], settings: [], questions: [], status: {}, gaps: [], covered: {} }
    end

    # Where a statement stands: its file below the directory of the spec, and its lines there.
    def position(line) = { file: @book.path_of(line), line: line.line, last_line: line.last_line }

    private
      def all(word) = @book.lines(word)

      # The record of a statement: what is its own, then what every statement may say, and where it stands.
      def record(line, **own)
        { **own, because: line.opts[:because], about: Plain.names(line.opts[:about]), area: Plain.name(line.area),
          at: position(line) }
      end
      def named(line, **own) = record(line, name: Plain.name(line.name), text: line.text, **own)

      def actor(line) = named(line, roles: @book.inner(line, :role).map { named(it, is: Plain.name(it.opts[:is])) })

      def scenario(line)
        steps = @book.inner(line, :step).each.with_index(1).map { |step, number| step(step, number) }
        named(line, hero: Plain.name(line.args[1]), status: Plain.name(line.opts.fetch(:status, :done)), steps:,
                    **way(line))
      end

      # Where a scenario or a journey goes, and what stands along it.
      def way(line)
        @book.along(line) => { events:, rules:, questions: }
        { areas: Plain.names(@book.areas_of(line)),
          along: { events: events.map { Plain.name(it.name) }, rules: rules.map { Plain.name(it.name) },
                   questions: questions.map { question(it) } } }
      end

      # action is nil for a step outside the system: its text says what happens.
      def step(line, number)
        who, action = line.args
        thing = @book.thing_of(@book.intro(action)) if action.is_a?(Symbol)
        record(line, number:, who: Plain.name(who), action: (Plain.name(action) if action.is_a?(Symbol)),
                     text: line.text, if: terms(line.opts[:if], thing),
                     effects: @book.follows(line).map { effect(it, thing) })
      end

      def journey(line)
        named(line, hero: Plain.name(line.args[1]), through: Plain.names(line.opts[:through]), **way(line))
      end

      # What an action and an event both say. The effects are all of them, those said in other areas too.
      def doing(line, **own)
        named(line, word: Plain.name(line.word), verb: Plain.name(@book.crud_of(line)),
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
                    never: @book.nevers(line).map { record(it.line, **conditions(it.line, thing)) })
      end

      # heirs are the roles that get it without being named: the roles of a named actor, and those that are also
      # a named role (is:). always: it has no condition, and no place that one must belong to for it.
      def possibility(permit, action)
        heirs = permit.who.flat_map { @book.heirs(it) }.uniq - permit.who
        record(permit.line, who: Plain.names(permit.who), heirs: Plain.names(heirs),
                            **conditions(permit.line, @book.thing_of(action)), also_outside: permit.also_outside,
                            always: permit.bare? && (permit.also_outside || @book.gate(action).nil?))
      end

      # verb and entity are nil when the effect names no thing that it touches. Its conditions are about the thing of the
      # action or event it follows.
      def effect(line, thing)
        verb, entity = line.opts.slice(*CRUD).first
        record(line, text: line.text, verb: Plain.name(verb), entity: Plain.name(entity),
                     **%i[to sets clears].to_h { [it, Plain.names(line.opts[it])] }, via: Plain.name(line.opts[:via]),
                     **conditions(line, thing), only: Plain.names(line.opts[:only]))
      end

      # The conditions of a line, which are about this thing.
      def conditions(line, thing) = %i[if unless].to_h { [it, terms(line.opts[it], thing)] }

      def terms(value, thing)
        Plain.terms(value) { |name| @book.sense(name, thing).to_h.transform_values { Plain.name(it) } }
      end

      # within is the statement in whose block it stands: nil, for the vocabulary has a question at the top level only.
      def question(line)
        within = line.within && { word: Plain.name(line.within.word), name: Plain.name(line.within.name) }
        record(line, text: line.text, recommended: line.opts[:recommended], assumed: line.opts[:assumed], within:)
      end
  end
end
