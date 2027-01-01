# frozen_string_literal: true

module Vademecum
  # One possibility: by: in the header or one allow line in the block; or one never line. With every condition.
  Permit = Data.define(:who, :ifs, :unlesses, :also_outside, :line) do
    def bare? = ifs.empty? && unlesses.empty?   # no condition of its own
  end

  # A statement that moves an entity through its life: from none of the states when it does from any.
  Move = Data.define(:line, :from, :to)

  # A name that lives inside one entity: a kind, a state, a feature and its values, a flag, a piece of information.
  Local = Data.define(:owner, :name, :sort, :line)

  # What a name in a condition is: its sort is :setting, :fixed (a condition word, one of FIXED) or one of VALUES, and
  # then entity is the one it is a value of, else nil. Both are nil for a name that is none of these.
  Sense = Data.define(:sort, :entity)

  VALUES = %i[kind state value flag role].freeze   # what a condition may name on a thing
  LOCAL = { kind: "a kind", state: "a state", feature: "a feature", value: "a value of a feature", flag: "a flag",
            info: "information", link: "a link", role: "a role" }.freeze
  SORTS = { who: [%i[actor role], "an actor or a role"], actor: [%i[actor], "an actor"],
            entity: [ENTITY, "a place, a thing or an actor"], home: [%i[place define], "a place or a thing"],
            thing: [%i[define], "a thing (define)"], external: [%i[external], "an outside service (external)"],
            doing: [%i[action event], "an action or an event"], action: [%i[action], "an action"],
            scenario: [%i[scenario], "a scenario"] }.freeze

  # A loaded spec: what it says, and whether it holds together.
  #
  # Once built, what it says does not change. What is looked up again and again (the statements of a word, the names
  # of a sort, what stands in a block, the roles a role is) is worked out the first time it is asked for and kept:
  # each memo is written once and frozen, so that an answer does not read the whole spec again for every name it meets.
  class Book
    attr_reader :said

    # said are the statements; below, the path of each file below the directory of the spec, by its absolute path.
    def initialize(said, below)
      @said, @below = said, below
      @intro = said.select { NAMING.include?(it.word) }.group_by(&:name)
      @inner = said.group_by(&:within)
      @local = said.select { it.within && ENTITY.include?(it.within.word) }.flat_map { locals_in(it) }.freeze
    end

    def files                    = @below.keys
    def intro(name)              = @intro[name]&.first
    def sort(name)               = intro(name)&.word
    def names(*words)            = (@names ||= {})[words] ||= @intro.keys.select { words.include?(sort(it)) }.freeze
    def inner(outer, word = nil)
      ((@inside ||= {}.compare_by_identity)[outer] ||= {})[word] ||=
        @inner.fetch(outer, []).select { word.nil? || it.word == word }.freeze
    end
    def lines(*words)            = (@lines ||= {})[words] ||= said.select { words.include?(it.word) }.freeze
    # What it is about; nil also for one that names two, which is refused: nobody can tell which of them is meant.
    def thing_of(doing)          = doing.opts.slice(*CRUD).values.then { it.first if it.one? }
    def creating(thing)          = (@creating ||= grouped(lines(:action)) { it.opts[:creates] }).fetch(thing, [])
    # What an action that creates a thing says the new one is: the names under if:, in its header or on an allow line.
    def given(maker) = [maker, *inner(maker, :allow)].flat_map { Vademecum.list(it.opts[:if]) }.grep(Symbol)
    # What a thing may be from the start: every starts_as, and what an action that creates it says the new thing is.
    def born(entity) = inner(entity, :starts_as).flat_map(&:args) + creating(entity.name).flat_map { given(it) }
    def crud_of(doing)           = doing.opts.slice(*CRUD).keys.first
    def locals(name = nil)       = name.nil? ? @local : local_names.fetch(name, [])
    def roles(actor)             = @intro.fetch(actor, []).flat_map { inner(it, :role) }.map(&:name)
    def steps(action)            = (@steps ||= grouped(lines(:step)) { it.args[1] }).fetch(action, [])
    # How far the scenarios whose steps use an action have come: :done when one of them has no status:, else
    # :in_progress when one is in progress, else :draft; :none when no step uses it (an action outside the scenarios).
    def standing(action)
      marks = steps(action).map { standing_of(it.within) }
      %i[done in_progress draft].find { marks.include?(it) } || :none
    end
    def standing_of(scenario) = scenario.opts[:status] || :done   # its mark; one without a mark is done
    # The actions the steps of a scenario or a journey use, each once, in the order the steps first use them.
    def doings_of(story)
      parts_of(story).flat_map { inner(it, :step) }.map { it.args[1] }.grep(Symbol).uniq.map { intro(it) }
    end
    # Who acts: each actor that has no roles, and each role, in the order of the spec.
    def acting = @acting ||= lines(:actor).flat_map { roles(it.name).empty? ? [it.name] : roles(it.name) }.freeze
    # The actions whose performer is the creator of a thing: those with creates: of it, and those with an effect that
    # creates it, wherever the effect stands. An event has no performer.
    def makers(thing)
      touching(:creates, thing).filter_map { doing_of(it) }.select { it.word == :action }.uniq.map(&:name)
    end
    def ownable?(thing)          = sort(thing) == :actor || intro(thing)&.opts&.key?(:of)
    def effects(doing)
      inner(doing, :effect) + (@apart ||= grouped(lines(:effect).reject(&:within), &:name)).fetch(doing.name, [])
    end
    def known?(name)             = @intro.key?(name) || local_names.key?(name)   # nil, or no symbol, is no name
    # The questions whose about: names it, in the order of the spec.
    def questions_about(name)
      (@asked ||= lines(:question).each_with_object({}) do |question, found|
        Vademecum.list(question.opts[:about]).uniq.each { (found[it] ||= []) << question }
      end.each_value(&:freeze)).fetch(name, [])
    end

    # The statement that says a value of an entity (its kinds or states line, its flag), or nil: two values said on one
    # line are of one family, and the entity has one of them at a time.
    def family(entity, value) = locals(value).find { it.owner == entity }&.line

    # What a name under if: or unless: means where the condition is about this thing. The answers in words and the
    # document of data both ask here.
    def sense(name, thing)
      return Sense.new(sort: :fixed, entity: nil) if FIXED.include?(name)
      return Sense.new(sort: :setting, entity: nil) if sort(name) == :setting

      sort = locals(name).find { it.owner == thing }&.sort || (:role if roles(thing).include?(name))
      Sense.new(sort:, entity: (thing if sort))
    end

    # Kinds, states, feature values and flags of an entity; for an actor also its roles.
    def values(entity, sorts = VALUES)
      (@owned ||= grouped(@local, &:owner)).fetch(entity, []).select { sorts.include?(it.sort) }.map(&:name) +
        (sorts.include?(:role) ? roles(entity) : [])
    end

    # The role, then whoever it also is (is:), and last the actor it is a role of.
    def lineage(who)
      (@lineage ||= {})[who] ||= begin
        chain = [who]
        while (line = intro(chain.last))&.word == :role && (up = line.opts[:is]) && !chain.include?(up)
          chain << up
        end
        (intro(who)&.word == :role ? [*chain, intro(who).within.name] : chain).freeze
      end
    end

    def heirs(who) = (@heirs ||= {})[who] ||= names(:role).select { it != who && lineage(it).include?(who) }.freeze

    # The place a thing lives in, following in:. The place itself for a place.
    def place_of(thing, seen = [])
      return thing if sort(thing) == :place

      up = intro(thing)&.opts&.dig(:in)
      place_of(up, [*seen, thing]) if up && !seen.include?(up)
    end

    # Whoever does it must belong to this place; creating the place itself is the exception.
    def gate(doing)
      thing = thing_of(doing)
      place = place_of(thing)
      place unless place.nil? || doing.word == :event || (crud_of(doing) == :creates && thing == place)
    end

    # The place that has a word to say on this line: the gate. None for a never line, which names nobody.
    def gate_of(permit, doing) = (gate(doing) if permit.who.any?)

    # Has a possibility "no conditions", as the prose prints it: none of its own, and no gate, which it would either
    # have to pass or, with also_outside:, be an exception to?
    def always?(permit, doing) = permit.bare? && gate_of(permit, doing).nil?

    # Is it the states line that says the life of an entity, not one of a feature?
    def life?(line) = line.word == :states && !line.args[1].is_a?(String)

    # The values that a states line lists: all of it for a life, what follows the name and sentence for a feature.
    def listed(states) = states.args.drop(states.args[1].is_a?(String) ? 2 : 0)

    # The initial one of them: the one chosen, or else the first one listed.
    def initial(states) = chosen(states)&.name || listed(states).first

    # The action or event that an effect belongs to; an action or an event itself.
    def doing_of(line) = line.word == :effect ? line.within || intro(line.name) : line

    # What moves an entity through its life, one Move for each statement that does. A move that names no from: starts
    # where its condition says the entity is (`if: :state` when the action is about this entity,
    # `if: { entity: :state }` when it is about another one), otherwise in any state.
    def moves_of(entity)
      states = values(entity.name, %i[state])
      touching(:changes, entity.name).filter_map do |line|
        to = Vademecum.list(line.opts[:to]) & states
        next if to.empty?

        conds = Vademecum.list(line.opts[:if])
        own   = thing_of(doing_of(line)) == entity.name ? conds.grep(Symbol) : []
        given = (own + conds.grep(Hash).flat_map { Vademecum.list(it[entity.name]) }) & states
        Move.new(line:, from: line.opts[:from] ? Vademecum.list(line.opts[:from]) : given, to:)
      end
    end

    # What an action that creates an entity says the new one is, where that is no initial state or value of it:
    # [value, action].
    def created_as(entity)
      lists = inner(entity, :states)
      later = lists.flat_map { listed(it) } - lists.map { initial(it) }
      creating(entity.name).flat_map { |maker| (given(maker) & later).map { [it, maker] } }
    end

    # The places and things that live in it (in:) or are its (of:), and the one and many lines that lead to it.
    def held_by(name)
      (@held ||= lines(:place, :define).each_with_object({}) do |entity, found|
        entity.opts.values_at(:in, :of).flatten.uniq.each { (found[it] ||= []) << entity }
      end.each_value(&:freeze)).fetch(name, [])
    end
    def linked_to(name) = (@linked ||= grouped(lines(:one, :many)) { target(it) }).fetch(name, [])

    def permits(action)
      (@permits ||= {}.compare_by_identity)[action] ||= begin
        header = Vademecum.list(action.opts[:by])
        Ractor.make_shareable((header.any? ? [action] : inner(action, :allow)).map do |line|
          Permit.new(who: header.any? ? header : line.args, ifs: Vademecum.list(line.opts[:if]),
                     unlesses: Vademecum.list(line.opts[:unless]), also_outside: line.opts[:also_outside] == true,
                     line:)
        end)
      end
    end

    # The lines of an action that name this one who, or a role they are.
    def permits_for(action, who) = permits(action).select { (it.who & lineage(who)).any? }
    # The accessed_by line of a place: who belongs to it, and through what.
    def entry(place) = inner(intro(place), :accessed_by).first

    def nevers(action)
      inner(action, :never).map do |line|
        Permit.new(who: [], ifs: Vademecum.list(line.opts[:if]), unlesses: Vademecum.list(line.opts[:unless]),
                   also_outside: false, line:)
      end
    end

    def check!
      problems = (twice + circles + said.flat_map { check(it) }).uniq
      raise Error, problems.join("\n") if problems.any?

      self
    end

    private
      # For a memo: the list grouped by a key, each group in the order of the list, and frozen.
      def grouped(list, &key) = list.group_by(&key).each_value(&:freeze)
      # The names in entities, each with the lines that say it.
      def local_names = @local_names ||= grouped(@local, &:name)

      def locals_in(line)
        found =
          case line.word
          when :kinds then line.args.map { [it, :kind] }
          when :states
            named = line.args[1].is_a?(String)
            values = line.args.drop(named ? 2 : 0).map { [it, named ? :value : :state] }
            named ? [[line.args[0], :feature], *values] : values
          when :flag then [[line.name, :flag]]
          when :one, :many then line.text ? [[line.name, link_sort(line)]] : []
          else []
          end
        found.select { |name, _| name.is_a?(Symbol) }
          .map { |name, sort| Local.new(owner: line.within.name, name:, sort:, line:) }
      end

      # A name introduced twice; a local name repeated in its entity or named like something outside it.
      def twice
        global = @intro.flat_map do |name, all|
          all.drop(1).map { "#{it.at}: :#{name} was already introduced at #{all.first.at}" }
        end
        products = lines(:product)
        global << "product is missing: a spec has exactly one product statement" if products.empty?
        global += products.drop(1).map { "#{it.at}: product stands once in the whole spec (#{products.first.at})" }
        global += rooted(products.first) if products.any?
        global += (@intro.keys & FIXED).map do
          "#{intro(it).at}: :#{it} is a condition word (if: :#{it}); pick another name"
        end
        local = @local.group_by { [it.owner, it.name] }.flat_map do |(owner, name), all|
          taken = intro(name) || FIXED.include?(name)
          (taken ? ["#{all.first.line.at}: :#{name} is already a name in the spec; in :#{owner} pick another"] : []) +
            all.drop(1).map { "#{it.line.at}: :#{name} was already introduced in :#{owner} (#{all.first.line.at})" }
        end
        # A states line with something else than names in it is refused, and may have been meant for a feature.
        once = said.select { it.within && (it.word == :kinds || (life?(it) && it.args.all?(Symbol))) }
          .group_by { [it.within, it.word] }
        global + local + once.values.flat_map do |all|
          all.drop(1).map do
            "#{it.at}: #{it.word == :kinds ? "kinds" : "states (the life of the entity)"} stands once in an entity"
          end
        end
      end

      # in: of the places and things, or is: of the roles, that leads back to where it starts: one error for a circle,
      # at the first of its lines. What is in itself, or itself, is said at its own line.
      def circles
        { in: lines(:place, :define), is: lines(:role).select { role(it).empty? } }.flat_map do |option, lines|
          rings(option, lines).map do |ring|
            links = ring.map { ":#{it.name} #{option}: :#{it.opts[option]} (#{it.at})" }
            "#{ring.first.at}: #{option}: goes round in a circle: #{links.join(", ")}"
          end
        end
      end

      # The circles that an option makes among lines, each its lines from the first one on, in the order in which one
      # leads to the next. Every line is walked through once. A name introduced twice leads nowhere.
      def rings(option, lines)
        named, walked = lines.reject { twice?(it.name) }.to_h { [it.name, it] }, {}
        named.each_value.filter_map do |start|
          way, line = [], start
          while line && !walked.key?(line.name)
            walked[line.name] = start
            way << line
            line = named[line.opts[option]]
          end
          next unless line && walked[line.name].equal?(start)

          ring = way.drop(way.index(line))
          ring.rotate(ring.index(ring.min_by { said.index(it) })) if ring.size > 1
        end
      end

      # A line that names no condition: neither if: nor unless:.
      def bare?(line) = !line.opts.key?(:if) && !line.opts.key?(:unless)

      # What the entity starts as, of the values that a states line lists: the one that a starts_as without a condition
      # names, or else the first one listed.
      def chosen(states)
        inner(states.within, :starts_as).find { it.name && bare?(it) && listed(states).include?(it.name) }
      end

      # The product opens the spec: the first statement of its file, and of main.rb when there are several files.
      def rooted(product)
        return ["#{product.at}: product stands in the file #{MAIN}, directly in the directory of the spec: that file " \
                "describes the product roughly"] if files.size > 1 && product.below != MAIN
        return [] if said.find { it.file == product.file } == product

        ["#{product.at}: product is the first statement of the file"]
      end

      # Is a name introduced by one of these words? One introduced twice is refused there, so either word counts here.
      def introduced?(name, words) = @intro.fetch(name, []).any? { words.include?(it.word) }
      def entity?(name)            = introduced?(name, ENTITY)
      def twice?(name)             = @intro.fetch(name, []).size > 1

      # Does an action or an effect create what is no entity, say a misspelt one, or an effect of no action, or of one
      # of two of its name, create this thing? Then nobody can tell that no action creates it.
      def makes_unknown?(thing)
        lines(:action, :effect).select { it.opts.key?(:creates) }.any? do |line|
          !entity?(line.opts[:creates]) ||
            (line.opts[:creates] == thing && (doing_of(line).nil? || (line.within.nil? && twice?(line.name))))
        end
      end

      # The checks below that read one statement to judge another say nothing when the one they read is itself refused:
      # they would call a true statement wrong. The refused one is said at its own line.

      # Is this name in a refused line of an entity, only not written as a symbol there, or not where a name goes? What
      # is neither a name nor a text there may stand in place of any name.
      def misnamed?(name, entity = nil)
        @misnamed ||= lines(:kinds, :states, :flag, :one, :many).flat_map do |line|
          wrong = %i[kinds states].include?(line.word) ? feature(line) : worded(line)
          wrong.empty? ? [] : Vademecum.atoms(line.args).map { [line.within.name, it] }
        end
        @misnamed.any? do |owner, said|
          (entity.nil? || owner == entity) && (!(String === said || Symbol === said) || said.to_s == name.to_s)
        end
      end

      # Does each name point at something introduced, of the right sort?
      def ref(line, value, sort)
        words, what = SORTS.fetch(sort)
        Vademecum.list(value).flat_map do |name|
          next ["#{line.at}: #{Vademecum.literal(name)} is not a name; a symbol goes here"] unless name.is_a?(Symbol)
          next [] if introduced?(name, words)

          ["#{line.at}: :#{name} is not #{what}.#{Vademecum.hint(name, names(*words))}"]
        end
      end

      # An option that names one thing. A list here would be read as one name, and what it says would be lost.
      def single(line, option, sort, instead = nil)
        return ref(line, line.opts[option], sort) unless line.opts[option].is_a?(Array)

        ["#{line.at}: #{option}: takes one name, not a list#{"; #{instead}" if instead}"]
      end

      # Is each a value of the entity, of one of these sorts? Silent when the entity is unknown: reported already.
      def value(line, values, entity, sorts)
        return [] unless entity?(entity)

        among, what = values(entity, sorts), Vademecum.either(sorts.map { LOCAL.fetch(it) })
        (Vademecum.list(values) - among).reject { it.is_a?(Symbol) && misnamed?(it, entity) }.map do
          "#{line.at}: #{Vademecum.literal(it)} is not #{what} in :#{entity}.#{Vademecum.hint(it, among)}"
        end
      end

      def check(line)
        about = Vademecum.list(line.opts[:about]).reject { known?(it) || (it.is_a?(Symbol) && misnamed?(it)) }
        about.map do
          next "#{line.at}: about: #{Vademecum.literal(it)} is not a name; a symbol goes here" unless it.is_a?(Symbol)

          "#{line.at}: :#{it} is not a name in the spec.#{Vademecum.hint(it, @intro.keys + locals.map(&:name))}"
        end +
          case line.word
          when :role        then role(line)
          when :place       then home(line) + door(line)
          when :define      then home(line) + ref(line, line.opts[:of], :actor)
          when :accessed_by then accessed(line)
          when :one, :many  then link(line)
          when :flag        then worded(line)
          when :kinds, :states then feature(line)
          when :starts_as   then value(line, line.args, line.within.name, %i[state value]) +
                                 conditions(line, line.within.name) + one_start(line)
          when :action      then doing(line) + deciders(line)
          when :event       then doing(line)
          when :allow       then nobody(line) + ref(line, line.args, :who) + conditions(line, thing_of(line.within)) +
                                 also_outside(line, line.within) + again(line)
          when :never       then never(line)
          when :effect      then effect(line)
          when :scenario    then ref(line, line.args[1], :who) + steps?(line) + status?(line)
          when :step        then step(line)
          when :journey     then journey(line)
          when :limit       then limit(line)
          when :setting     then ref(line, line.opts[:by], :who)
          when :formula     then formula(line)
          when :example     then wrong(line)
          when :question
            Vademecum.sentence?(line.text) ? [] : ["#{line.at}: question takes a question in quotes that is not empty"]
          else []
          end
      end

      # A starts_as without a condition names what the entity starts as, so a list of states has at most one such line.
      def one_start(line)
        return [] unless line.name && bare?(line)

        list  = inner(line.within, :states).find { listed(it).include?(line.name) }
        named = chosen(list) if list && feature(list).empty?
        return [] if named.nil? || named.equal?(line)

        one = life?(list) ? "one initial state" : "one initial value of :#{list.name}"
        ["#{line.at}: starts_as :#{line.name} has no condition, and neither has starts_as :#{named.name} " \
         "(#{named.at}); :#{line.within.name} has #{one}, so leave one of the two out or say when it holds " \
         "(if:, unless:)"]
      end

      def steps?(line) = inner(line, :step).empty? ? ["#{line.at}: scenario :#{line.name} has no steps"] : []

      # status: marks a scenario that the system does not do (yet): one of the marks, one symbol. Without it the
      # scenario is done, so :done is not written.
      def status?(line)
        mark = line.opts.fetch(:status) { return [] }
        return [] if MARKS.key?(mark)
        return ["#{line.at}: leave status: :done out: a scenario without status: is done (the system does it)"] if
          mark == :done

        near = mark.is_a?(Symbol) || mark.is_a?(String) ? Vademecum.hint(mark, MARKS.keys) : ""
        ["#{line.at}: status: takes #{Vademecum.either(MARKS.keys.map { ":#{it}" })}, not " \
         "#{Vademecum.literal(mark)}.#{near} A scenario without status: is done (the system does it)."]
      end

      def role(line)
        return [] unless line.opts.key?(:is)
        return single(line, :is, :who) if line.opts[:is].is_a?(Array)
        return ["#{line.at}: is: #{Vademecum.literal(line.opts[:is])} is not a name; a symbol goes here"] unless
          line.opts[:is].is_a?(Symbol)

        among = roles(line.within.name) - [line.name]
        among.include?(line.opts[:is]) ? [] : ["#{line.at}: :#{line.opts[:is]} is not another role of the actor " \
                                               ":#{line.within.name}.#{Vademecum.hint(line.opts[:is], among)}"]
      end

      # in: names a place or a thing, another one, and only one.
      def home(line)
        return ["#{line.at}: :#{line.name} does not live in itself (in:)"] if
          line.opts[:in] == line.name

        single(line, :in, :home, "a thing lives in exactly one place or thing")
      end

      # Is what in: of a thing says refused at its own line: no place and no thing, or the thing itself?
      def homeless?(thing)
        up = intro(thing)&.opts&.dig(:in)
        !up.nil? && (up == thing || !introduced?(up, SORTS.fetch(:home).first))
      end

      # Is that so of the thing, or of what it lives in? Then nobody can tell which place it is in, so a check that asks
      # for it says nothing. A place is its own.
      def adrift?(thing, seen = [])
        return false if sort(thing) == :place
        return true if twice?(thing) || homeless?(thing) || seen.include?(thing)   # the last: a circle

        up = intro(thing)&.opts&.dig(:in)
        !up.nil? && adrift?(up, [*seen, thing])
      end

      # Does following in: from a thing lead back to it?
      def circling?(thing)
        seen, up = [], intro(thing)&.opts&.dig(:in)
        seen, up = [*seen, up], intro(up)&.opts&.dig(:in) while up && up != thing && !seen.include?(up)
        up == thing
      end

      # Without a name an allow line lets nobody in, and an accessed_by line says nobody belongs; neither reads so.
      def nobody(line)
        line.args.empty? ? ["#{line.at}: #{line.word} names at least one actor or role: #{line.word} :who"] : []
      end

      # A name that an allow line above it in the block has too, with the same conditions, in whatever order.
      def again(line)
        earlier = alike(line)
        line.args.select { introduced?(it, SORTS.fetch(:who).first) }.filter_map do |who|
          first = earlier.find { it.args.include?(who) } or next
          "#{line.at}: allow: :#{who} stands twice with the same conditions (#{first.at}); only one of them would " \
            "count. Write #{once(who, first, line)}"
        end
      end

      # What to write in place of a name that two allow lines have, so that nothing either of them says is lost. Where
      # one of them names somebody else too, its reason and what it is about are said of that one as well, and the
      # second line's are not: then the name goes on a line of its own, with all that both lines say.
      def once(who, first, line)
        return "each name once#{kept(first, line)}" if first.args.tally == line.args.tally || !kept(first, line)

        reasons = [first, line].filter_map { it.opts[:because] }.uniq
        abouts  = [first, line].map { Vademecum.list(it.opts[:about]).sort_by(&:to_s) }.reject(&:empty?).uniq
        ":#{who} once, on a line of its own under the same conditions#{holding(reasons.size, abouts.size)}"
      end

      # Where the reason of a line that says what one above it says goes, and the names it is about, where that one does
      # not have them.
      def kept(first, line)
        was, is    = [first, line].map { it.opts[:because] }
        had, names = [first, line].map { Vademecum.list(it.opts[:about]) }
        reasons = is.nil? || is == was ? 0 : [was, is].compact.size
        abouts  = if (names - had).empty? then 0
                  else (had - names).empty? ? 1 : 2
                  end
        holding(reasons, abouts)
      end

      # How one line holds the reasons and the lists of names of none, one or both of two lines: one because: takes one
      # sentence, one about: a list of names, none of them twice.
      def holding(reasons, abouts)
        said = [[nil, "its reason", "both reasons in one because:"][reasons],
                [nil, "its about:", "the names of both in one about:, each once"][abouts]].compact
        ", with #{said.join(" and ")}" if said.any?
      end

      # The lines of its word above it in the block that have the same conditions, in whatever order.
      def alike(line)
        said = lambda do |one|
          %i[if unless].map { Vademecum.list(one.opts[it]).sort_by(&:hash) } << one.opts[:also_outside]
        end
        inner(line.within, line.word).take_while { !it.equal?(line) }.select { said.(it) == said.(line) }
      end

      def door(place)
        return [] if inner(place, :accessed_by).size == 1

        ["#{place.at}: place :#{place.name} needs one accessed_by line"]
      end

      # Who may belong, and through which thing: one that lives in this place and is somebody's.
      def accessed(line)
        found = nobody(line) + ref(line, line.args, :who)
        return found unless line.opts.key?(:through)

        via = line.opts[:through]
        found += single(line, :through, :thing)
        return found if found.any? || homeless?(via) || twice?(via) || circling?(via)
        return [] if intro(via).opts[:in] == line.within.name && intro(via).opts[:of]

        found + ["#{line.at}: :#{via} must stand in: :#{line.within.name} and be somebody's (of:) for anyone to " \
                 "belong through it"]
      end

      # A bare name is a thing or an actor; a name with a sentence is information, or with is: a link in a role.
      def link(line)
        found = worded(line)
        return found if found.any?
        return ["#{line.at}: optional: takes only true: one or none"] if
          line.opts.key?(:optional) && line.opts[:optional] != true
        return ["#{line.at}: is: goes with a name and its sentence: #{line.word} :name, \"sentence\", is: :thing"] if
          !line.text && line.opts.key?(:is)

        line.text ? single(line, :is, :entity) : ref(line, line.name, :entity)
      end

      # A name inside an entity is a symbol; the sentence after it is a quoted one that says something.
      def worded(line)
        name, sentence = line.args
        return [] if name.is_a?(Symbol) && (line.args.size == 1 || Vademecum.sentence?(sentence))

        ["#{line.at}: #{line.word}: the name is a symbol (:name), and the sentence after it is a quoted string that " \
         "is not empty"]
      end

      # kinds and states: values as names, a sentence after each (name: "sentence") or none; a named feature
      # opens with its name and sentence.
      def feature(line)
        named = line.word == :states && line.args[1].is_a?(String)
        values = line.args.drop(named ? 2 : 0)
        return [] if values.size >= 2 && values.all?(Symbol) && (!named || worded(line).empty?) &&
          line.sentences.values.all? { Vademecum.sentence?(it) }

        ["#{line.at}: #{line.word} lists at least two values as names; a sentence stands after the name of a value " \
         "(name: \"sentence\"), and a feature starts with its name and sentence"]
      end

      # An action or event names exactly one thing and what it does to it; from: and to: are states of that thing.
      def doing(line)
        named = line.opts.slice(*CRUD)
        return ["#{line.at}: #{line.word} :#{line.name} says what it does to a thing with exactly one of: " \
                "#{CRUD.map { "#{it}:" }.join(" ")}"] unless named.size == 1

        found = single(line, named.keys.first, :entity, "write one #{line.word} for each thing") +
                single(line, :via, :external)
        return found if found.any?

        moves = Vademecum.list(line.opts[:from]) + Vademecum.list(line.opts[:to])
        return found + ["#{line.at}: from: and to: go only with changes:"] unless named.key?(:changes) || moves.empty?

        thing = named.values.first
        soft = (moves & values(thing, %i[value])).reject { misnamed?(it, thing) }
        return soft.map do
          "#{line.at}: :#{it} is a value of a feature of :#{thing}, not a state of its life; from: and to: in " \
            "a header move a thing through its life. Write it in the block: " \
            "effect \"…\", changes: :#{thing}, to: :#{it}"
        end if soft.any?

        found + value(line, moves, thing, %i[state])
      end

      # One possibility in the header (by:), several in the block (allow), never both.
      def deciders(line)
        header, block = Vademecum.list(line.opts[:by]), inner(line, :allow)
        return ["#{line.at}: action :#{line.name} does not say who may: no by: in the header, no allow in the block"] if
          header.empty? && block.empty?
        return ["#{line.at}: action :#{line.name} has by: in the header and allow in the block; " \
                "write several possibilities in the block"] if header.any? && block.any?
        return ["#{line.at}: if:, unless: and also_outside: in the header go together with by:; " \
                "with allow lines in the block, write the condition on each allow line"] if
          header.empty? && line.opts.slice(:if, :unless, :also_outside).any?
        return [] if header.empty?

        ref(line, header, :who) + conditions(line, thing_of(line)) + also_outside(line, line)
      end

      def also_outside(line, action)
        return ["#{line.at}: also_outside: takes only true"] if
          line.opts.key?(:also_outside) && line.opts[:also_outside] != true
        return [] unless line.opts[:also_outside] && entity?(thing_of(action)) && gate(action).nil?
        return [] if adrift?(thing_of(action))

        ["#{line.at}: also_outside: means nothing: :#{thing_of(action)} does not live in any place"]
      end

      def never(line)
        return ["#{line.at}: never needs if: or unless:"] unless line.opts.key?(:if) || line.opts.key?(:unless)

        found = conditions(line, thing_of(line.within))
        first = alike(line).first if found.empty?
        return found unless first

        ["#{line.at}: never stands twice with the same conditions (#{first.at}); only one of them would count. " \
         "Write each never once#{kept(first, line)}"]
      end

      # if: and unless: take a value of the thing (kind, state, flag, role), a setting, :creator, :own,
      # { other: :value } or a sentence. Nothing at all is no condition.
      def conditions(line, entity)
        %i[if unless].select { line.opts.key?(it) }.flat_map do |option|
          given = line.opts[option]
          next [formless(line, option, given)] if Vademecum.nothing?(given)

          Vademecum.list(given).flat_map { condition(line, option, it, entity) } +
            never_at_once(line, option, entity) + never_of_another(line, option, entity)
        end + undone(line, entity)
      end

      # The kinds, states and values among names, by the line of the entity that lists them: it has one of a line at a
      # time. A line that is refused, or a name said twice, does not tell what goes with what.
      def families(entity, names)
        found = names.grep(Symbol).filter_map do |name|
          said = locals(name).select { it.owner == entity }
          said.first if said.one? && %i[kind state value].include?(said.first.sort) && feature(said.first.line).empty?
        end
        found.group_by(&:line)
      end

      # Names under an option of which a thing has only one at a time: two of its kinds, two states of its life, two
      # values of one feature.
      def never_at_once(line, option, entity)
        pairs(line, option, entity).map do |list, them|
          "#{exclusive(line, option, them.map { ":#{it.name}" }, entity, list)}#{one_or_other(line, option, entity)}"
        end
      end

      def pairs(line, option, entity) = families(entity, Vademecum.list(line.opts[option])).select { _2.size > 1 }

      # The same of conditions on another thing, each of which names one value or a choice of them: all of one line of
      # that thing, and none that every one of the conditions leaves. One or the other is a choice in braces, but not
      # where one of the braces names something else too, which holds together with it.
      def never_of_another(line, option, entity)
        rivals(line, option, entity).map do |other, list, given, held|
          said = given.map { Vademecum.literal({ other => it.one? ? it.first : it }) }
          "#{exclusive(line, option, said, other, list)}" +
            if held.all?(&:one?)
              "; if one of them is enough, write #{Vademecum.literal({ other => given.flatten.uniq })}"
            else one_or_other(line, option, entity).to_s
            end
        end
      end

      # The conditions under an option that rule one another out: the other thing they are about, the line of it that
      # lists the values, the values each names, and the { … } each stands in.
      def rivals(line, option, entity)
        all = Vademecum.list(line.opts[option]).grep(Hash).flat_map do |held|
          held.map { |other, given| [other, Vademecum.list(given), held] }
        end
        all.group_by(&:first).select { |other, _| one_meant?(entity, other) }.flat_map do |other, them|
          choices = them.group_by do |_, given, _|
            found = families(other, given)
            found.keys.first if found.one? && found.values.first.size == given.size
          end
          choices.select { |list, some| list && some.map { it[1] }.reduce(:&).empty? }
            .map { |list, some| [other, list, some.map { it[1] }, some.map(&:last)] }
        end
      end

      # How such a list is written when one or the other is meant: a line of the same word for each, each with one of
      # them. Under unless: two lines would each let in what the other keeps out, so the header of an action takes never
      # lines, which stand for all that by: names, and any other line says what is left (remaining). A step has none: it is
      # taken in one situation. Nor is there one where the lines would have to part more than one such list: then each
      # pair needs a line.
      def one_or_other(line, option, entity)
        return if parted(line, line.word == :action ? [option] : %i[if unless], entity).size > 1

        said = case [line.word, option]
               in [:action, :if] then "allow for each in the block, in place of by:"
               in [:action, :unless] then "never if: for each in the block"
               in [:allow | :never | :effect | :starts_as => word, :if] then "#{word} for each"
               in [:allow | :never | :effect | :starts_as => word, :unless]
                 left = remaining(line, entity) or return
                 "#{word} with if: in place of unless: #{left}"
               else return
               end
        "; if one of them is enough, write one #{said}"
      end

      # What a thing may be when it is none of those under unless:, one line for each, or nil. It is always of one of
      # its kinds, in one state of its life and has one value of a feature, the first one from the start. Not where the
      # list holds something else, which holds together with them, where if: names one of them already, or where the
      # line says what a new thing starts as.
      def remaining(line, entity)
        given = Vademecum.list(line.opts[:unless])
        list, them = pairs(line, :unless, entity).first
        return if them.nil? || them.size < given.size || families(entity, Vademecum.list(line.opts[:if])).key?(list)
        return if (line.word == :allow && crud_of(line.within) == :creates) ||
          (line.word == :starts_as && listed(list).include?(line.name))

        left = listed(list) - given
        what = { kind: "kind", state: "state", value: "value" }.fetch(them.first.sort)
        of   = " of :#{list.name}" if what == "value"
        return if left.empty?

        "#{left.one? ? "for the other #{what}" : "for each of the other #{what}s"}#{of}: " \
          "#{together(left.map { ":#{it}" })}"
      end

      # The lists of conditions under these options that only a line for each can part.
      def parted(line, options, entity)
        options.flat_map do |option|
          pairs(line, option, entity).values.map { |them| [option, them.map(&:name)] } +
            rivals(line, option, entity).map(&:last).reject { it.all?(&:one?) }.map { [option, it] }
        end.uniq
      end

      def exclusive(line, option, said, entity, list)
        one = if list.word == :kinds then "is of one of its kinds"
              else life?(list) ? "is in one of its states" : "has one value of :#{list.name}"
              end
        "#{line.at}: #{option}: #{together(said)} can never hold at once: :#{entity} #{one} at a time"
      end

      # Is it for certain that conditions on another thing all mean the same one of its kind? Only where one tie joins
      # the two, and it leads from the thing of the statement to a single one: in: of it, or a one line. With two ties,
      # many, a tie from the other side alone or none, two may be meant; so may an actor, as whoever acts is one too.
      def one_meant?(entity, other)
        return false if entity == other || [entity, other].any? { twice?(it) || !entity?(it) } || sort(other) == :actor

        ties = ->(from, to) do
          home, whose = intro(from).opts.values_at(:in, :of).map { Vademecum.list(it) }
          [*(home + whose).grep(to).map { :one }, *linked_to(to).select { it.within.name == from }.map(&:word)]
        end
        ties.(entity, other) == [:one] && ties.(other, entity).empty?
      end

      # The conditions on other things under if: or unless:, one by one: the thing and the values it may have.
      def parts(given) = Vademecum.list(given).grep(Hash).flat_map(&:to_a).map { [_1, Vademecum.list(_2)] }

      # A list in to: of an effect is a choice, and there is none between a state and a value of a feature, nor between
      # two features: a thing has one of each.
      def mixed(line, entity)
        found = families(entity, Vademecum.list(line.opts[:to]))
        return [] if found.size < 2

        said = found.map do |list, them|
          one, what = them.one?, life?(list) ? "of the life" : "of :#{list.name}"
          "#{together(them.map { ":#{it.name}" })} #{one ? "is a" : "are"} " \
            "#{life?(list) ? "state" : "value"}#{"s" unless one} #{what}"
        end
        ["#{line.at}: to: #{said.join(", and ")}; a list there is a choice, so it names states of the life, or " \
         "values of one feature; where #{found.size > 2 ? "all of them" : "both"} follow, write one effect for each"]
      end

      # unless: holds when all its conditions do; where if: asks for all of them, it takes away every case. One on
      # another thing holds too where if: leaves that thing fewer values.
      def undone(line, entity)
        ifs, unlesses = line.opts.values_at(:if, :unless).map { Vademecum.list(it) }
        return [] if unlesses.empty? || unlesses.any? { !follows?(it, ifs, entity) }

        said = together(unlesses.map { Vademecum.literal(it) })
        why  = if (unlesses - ifs).empty? then "if: and unless: both say #{said}"
               else "unless: #{said} #{unlesses.one? ? "holds" : "hold"} whenever if: does"
               end
        ["#{line.at}: #{why}, so this can never hold"]
      end

      # Does a condition hold whenever all these do? One on another thing may be about another one of its kind.
      def follows?(condition, ifs, entity)
        return ifs.include?(condition) unless Hash === condition

        condition.any? && parts(condition).all? do |other, values|
          one_meant?(entity, other) &&
            parts(ifs).any? { |one, given| one == other && given.any? && (given - values).empty? }
        end
      end

      # What is none of the forms of a condition: nobody could check the names in it, nor say it in an answer.
      def formless(line, option, given)
        "#{line.at}: #{option}: #{Vademecum.literal(given)} is no condition. #{option}: takes a name, " \
          "{ thing: :name }, a sentence, or a list of those"
      end

      def condition(line, option, condition, entity)
        case condition
        in String unless Vademecum.sentence?(condition)
          ["#{line.at}: a condition is a name or a sentence that is not empty"]
        in String then []
        in {} then [formless(line, option, condition)]
        in Hash
          condition.flat_map do |other, is|
            next [formless(line, option, { other => is })] if
              other.nil? || other.is_a?(Array) || Vademecum.list(is).empty?

            ref(line, other, :entity).then { it.empty? ? value(line, is, other, VALUES) : it }
          end
        in Symbol unless entity?(entity) then []
        in Symbol if FIXED.include?(condition) && known?(condition) then []   # a name of the spec, refused as one
        in :creator
          return [] if makers(entity).any? || makes_unknown?(entity)

          ["#{line.at}: :creator means nothing for :#{entity}: no action creates it, directly or by an effect " \
           "(creates:)"]
        in :own
          return [] if ownable?(entity) || twice?(entity)

          ["#{line.at}: :own means nothing for :#{entity}: it is not somebody's (of:) and is not an actor"]
        in Symbol if introduced?(condition, %i[setting]) || values(entity).include?(condition) then []
        in Symbol if misnamed?(condition, entity) then []
        in Symbol
          among = values(entity) + names(:setting)
          ["#{line.at}: :#{condition} is not a state, a kind, a value of a feature, a flag or a role in :#{entity}, " \
           "nor a setting, nor the word :creator or :own.#{Vademecum.hint(condition, among)}"]
        else ["#{line.at}: the condition #{Vademecum.literal(condition)} is neither a name nor a sentence"]
        end
      end

      # In a block the effect belongs to that action or event; outside, its first word names one from another file.
      def effect(line)
        return ["#{line.at}: effect outside a block starts with the name of one action or event: " \
                "effect :action, \"…\""] unless line.within || line.name

        subject = line.within || intro(line.name)
        found   = line.within ? [] : ref(line, line.name, :doing)
        return found + ["#{line.at}: effect needs a sentence"] unless Vademecum.sentence?(line.text)
        return found if found.any?

        unsure = line.within.nil? && twice?(line.name)   # which of the two it is of
        before, after = line.args.take_while { !it.is_a?(String) }, line.args.drop_while { !it.is_a?(String) }.drop(1)
        extra = before.drop(line.name ? 1 : 0) + after
        return ["#{line.at}: effect in a block does not repeat the name of the action"] if line.within && line.name
        return ["#{line.at}: effect takes one sentence and options, not also " \
                "#{extra.map { Vademecum.literal(it) }.join(", ")}"] unless extra.empty?
        return ["#{line.at}: write an effect of an action or event from the same file in its block (:#{line.name}, " \
                "#{subject.at})"] if !line.within && subject.file == line.file && !unsure

        touched = line.opts.slice(:creates, :changes, :deletes)
        return ["#{line.at}: effect names at most one thing: creates:, changes: or deletes:"] if touched.size > 1

        found = single(line, touched.keys.first, :entity, "write one effect for each thing") +
                single(line, :via, :external, "write one effect for each outside service")
        marks = line.opts.slice(:to, :sets, :clears)
        changed = touched[:changes]
        found << "#{line.at}: to:, sets: and clears: go with an effect that has changes:" if marks.any? && !changed
        if found.empty? && changed
          sets, clears = line.opts.values_at(:sets, :clears).map { Vademecum.list(it) }
          found += value(line, line.opts[:to], changed, %i[state value]) + mixed(line, changed) +
                   value(line, sets + clears, changed, %i[flag])
          found += (sets & clears).map do
            "#{line.at}: sets: and clears: both name #{Vademecum.literal(it)}; one effect either sets a flag or " \
              "clears it"
          end
        end
        thing = thing_of(subject) unless unsure
        found + conditions(line, thing) + value(line, line.opts[:only], thing, %i[kind state value])
      end

      # A step is somebody and an action they may perform, or somebody and a sentence (a step outside the system).
      def step(line)
        who, action = line.args
        return ["#{line.at}: a step names one actor or role and one action, not a list; write one step for each"] if
          who.is_a?(Array) || action.is_a?(Array)
        found = misplaced(line)
        return found if found.any?

        found = ref(line, who, :who)
        return found + outside(line) unless action.is_a?(Symbol)

        found += ref(line, action, :action)
        return found if found.any? || twice?(action)

        allowed = permits(intro(action)).flat_map(&:who).uniq
        found << "#{line.at}: :#{who} may not :#{action}; these may: #{allowed.map { ":#{it}" }.join(", ")}" if
          (lineage(who) & allowed).empty? && decided?(intro(action)) && settled?(who)
        return found << "#{line.at}: if: #{Vademecum.literal(line.opts[:if])} is no condition. if: on a step takes " \
                        "#{Vademecum.either(VALUES.map { LOCAL.fetch(it) })} of the thing of its action" if
          line.opts.key?(:if) && Vademecum.nothing?(line.opts[:if])
        thing = thing_of(intro(action))
        found + value(line, line.opts[:if], thing, VALUES) + never_at_once(line, :if, thing)
      end

      # Does an action say who may, and does whoever takes a step hold as a role? Where not, that is said at its line.
      def decided?(action)
        header, block = Vademecum.list(action.opts[:by]), inner(action, :allow)
        whos = header + block.flat_map(&:args)
        header.empty? != block.empty? && block.none? { it.args.empty? } &&
          whos.all? { introduced?(it, SORTS.fetch(:who).first) && !twice?(it) }
      end

      def settled?(who)
        chain = lineage(who)
        roles = chain.filter_map { intro(it) }.select { it.word == :role }
        chain.none? { twice?(it) } && roles.all? { role(it).empty? } &&
          !roles.last&.opts&.key?(:is)   # the last: a circle
      end

      # A step takes three forms, and anything else would be dropped without a word. What is missing, and who takes it,
      # is said by the checks that ask for it.
      def misplaced(line)
        said = line.args.map { Vademecum.literal(it) }
        case line.args
        in [] | [_] | [Symbol, Symbol | String] then []
        in [_, String => sentence] unless Vademecum.sentence?(sentence) then []
        in [Symbol, Symbol, sentence] if Vademecum.sentence?(sentence) then []
        in [_, String, Symbol]
          ["#{line.at}: the action stands before the sentence: step #{said.values_at(0, 2, 1).join(", ")}"]
        else ["#{line.at}: step takes :who, :action, \"sentence\" or :who, \"sentence\", not #{said.join(", ")}"]
        end
      end

      # A step outside the system is its sentence: it has no action, so nothing that if: could be about.
      def outside(line)
        return ["#{line.at}: a step needs an action or a sentence"] unless Vademecum.sentence?(line.text)
        return [] unless line.opts.key?(:if)

        ["#{line.at}: if: means nothing on a step outside the system: there is no action whose thing it could be " \
         "about; the condition belongs in the step's sentence"]
      end

      def journey(line)
        through = Vademecum.list(line.opts[:through])
        ref(line, line.args[1], :who) + ref(line, through, :scenario) +
          (through.empty? ? ["#{line.at}: journey :#{line.name} needs through: [scenarios in order]"] : [])
      end

      def limit(line)
        amount, unit = line.args[2..]
        per = Vademecum.list(line.opts[:per])
        wrong = if !finite?(amount) then "limit needs a number, not #{Vademecum.literal(amount)}"
                elsif amount.negative?
                  "limit needs a number that is not below zero, not #{Vademecum.literal(amount)}"
                end
        timed = per.size == 2 && finite?(per[0]) && per[0].positive? && TIME.include?(per[1])
        near  = Vademecum.hint(per.last, TIME) unless TIME.include?(per.last)
        [*("#{line.at}: #{wrong}" if wrong),
         *("#{line.at}: #{Vademecum.literal(unit)} is not a unit.#{Vademecum.hint(unit, UNITS)}" unless
           UNITS.include?(unit)),
         *("#{line.at}: per: takes [number above zero, unit of time], not #{Vademecum.literal(per)}.#{near}" unless
           per.empty? || timed)]
      end

      def finite?(number) = number.is_a?(Numeric) && number.finite?   # not Infinity, nor NaN

      # A formula is code, and none of its inputs is called like what an example says besides them.
      def formula(line)
        code = line.args.first
        return ["#{line.at}: formula takes a formula written as code: ->(a:, b:) { … }"] unless code.is_a?(Proc)

        first = inner(line.within, :formula).first
        return ["#{line.at}: formula stands once in a rule (#{first.at}); a second way to calculate is another " \
                "rule"] unless first.equal?(line)
        return ["#{line.at}: formula takes its inputs by name, as an example gives them: ->(a:, b:) { … }"] if
          code.parameters.any? { |kind, _| %i[req opt rest].include?(kind) }

        inputs = code.parameters.filter_map { |kind, name| name if %i[key keyreq].include?(kind) }
        (inputs & [:gives, *REASONS]).map do
          "#{line.at}: formula: #{it}: cannot be an input: on an example #{it}: is " \
            "#{it == :gives ? "the result" : "an option"}, so the formula would never get it"
        end
      end

      # An example that disagrees with its rule's formula, or that the formula cannot take.
      def wrong(example)
        rule    = example.within
        line, *more = inner(rule, :formula)
        return ["#{example.at}: example without formula"] if line.nil?
        return [] if more.any? || formula(line).any?   # said at the line of the formula

        return ["#{example.at}: example needs gives:"] unless example.opts.key?(:gives)

        floats = example.opts.select { |_, value| Vademecum.bounds(value).any?(Float) }.keys
        return ["#{example.at}: #{floats.join(", ")}: decimal fraction; write exact numbers, for example 0.23r"] if
          floats.any?

        inputs, gives = example.opts.except(:gives, *REASONS), example.opts[:gives]
        got = line.args.first.call(**inputs)
        return [] if got == gives

        ["#{example.at}: the formula of :#{rule.name} gives #{Vademecum.literal(got)}, but the example says " \
         "#{Vademecum.literal(gives)}"]
      rescue *ENDING => error
        (line || example).then { Vademecum.placed(error, it.file, it.line) }   # a signal may come before line is known
        raise
      # A formula is code: whatever else it raises is said at the example, also what would end the program.
      rescue Exception => error
        return ["#{example.at}: the formula of :#{rule.name} does not take these inputs: #{Vademecum.told(error)}"] if
          ArgumentError === error && !takes?(line.args.first, inputs.keys)

        ["#{example.at}: the formula of :#{rule.name} could not calculate this example (#{Vademecum.raised(error)})"]
      end

      # Does a formula take inputs of these names, all that it needs among them? What it raises then is not about them.
      def takes?(formula, given)
        known = formula.parameters.group_by(&:first).transform_values { |all| all.map(&:last) }
        (known.fetch(:keyreq, []) - given).empty? &&
          (known.key?(:keyrest) || (given - known.values_at(:key, :keyreq).compact.flatten).empty?)
      end
  end
end
