# frozen_string_literal: true

module Vademecum
  # What the longer answers say, worked out before it is put into words: the prose (answers.rb) and the document of data
  # (data.rb) are both made from these values.
  class Book
    # What waits: the scenarios in progress and the drafts, each a Marked; every open question, an Asked, those with
    # assumed: apart, in the order in which they hold work up. A question along several marked scenarios is there once,
    # also one said twice on one line; said so along none of them, it is there twice.
    Waits  = Data.define(:progress, :drafts, :assumed, :questions)
    Marked = Data.define(:line, :questions)          # a marked scenario, and the questions along its way
    Asked  = Data.define(:line, :progress, :drafts)  # a question, and the names of the marked scenarios it is along

    # First the questions along the way of a scenario in progress, then those of a draft, then the others.
    def waits
      progress, drafts = %i[in_progress draft].map do |mark|
        marked(mark).map { Marked.new(line: it, questions: along(it).questions) }
      end
      held  = [*progress, *drafts].flat_map(&:questions).uniq
      along = ->(question, all) { all.select { it.questions.include?(question) }.map { it.line.name } }
      asked = [*held, *(lines(:question) - held)].map do
        Asked.new(line: it, progress: along.(it, progress), drafts: along.(it, drafts))
      end
      assumed, questions = asked.partition { it.line.opts.key?(:assumed) }
      Waits.new(progress:, drafts:, assumed:, questions:)
    end

    # What stands along the way of a scenario or a journey: what happens by itself to what the story touches, and
    # the rules, limits and questions about any of it.
    Along = Data.define(:events, :rules, :questions)

    # What stands along the way: the events that act on a thing the story touches, the rules and limits about any of
    # it or of them, and the questions about any of that. Both the story (scenario) and status count from here.
    def along(line)
      touched = touched_by(line, parts_of(line))
      events = lines(:event).select { touched.include?(thing_of(it)) }
      touched += events.map(&:name)
      about = ->(words) { lines(*words).select { (Vademecum.list(it.opts[:about]) & touched).any? } }
      rules = about.(%i[rule limit])
      touched += rules.map(&:name)   # a question about a rule on the way is a question on the way
      Along.new(events:, rules:, questions: about.([:question]))
    end

    # The areas a scenario or a journey goes through: its own, those of its scenarios, those of the actions of its
    # steps. None: it is about the whole product.
    def areas_of(line) = [line, *parts_of(line), *doings_of(line)].filter_map(&:area).uniq

    # The effects that follow when a step is taken, in the order of effects: those of its action, without the ones said
    # for another kind or state than the step is taken for. None for a step outside the system.
    def follows(step)
      doing = taken(step) or return []
      effects(doing).reject { beside?(it.opts[:if], it.opts[:unless], step, doing) }
    end

    # Who may take a step, and when never: the possibilities of its action that name who takes it or a role they are,
    # and the never lines, both without what is said for another kind or state than the step is taken for. None for
    # a step outside the system.
    def permits_at(step)
      doing = taken(step) or return []
      permits_for(doing, step.args[0]).reject { beside?(it.ifs, it.unlesses, step, doing) }
    end

    def nevers_at(step)
      doing = taken(step) or return []
      nevers(doing).reject { beside?(it.ifs, it.unlesses, step, doing) }
    end

    # The action of a step; nil for a step outside the system, whose second argument is a sentence.
    def taken(step) = (intro(step.args[1]) if step.args[1].is_a?(Symbol))

    # What the test files name, set against the spec. found is what the walk found (Tests::Found).
    Covered = Data.define(:found, :scenarios, :strangers, :actions, :twisted) do
      def readings = actions.sum(&:readings)
      def unusable = actions.sum(&:unusable)
    end
    # A scenario, whether its name can stand in a marker, and the markers that name it.
    Sought = Data.define(:line, :usable, :markers) do
      def named? = markers.any?
    end
    # A name after scenario : that no scenario has: what else it is in the spec (a Known) or a near name of one.
    Stranger = Data.define(:name, :known, :near, :markers)
    Known    = Data.define(:sort, :entity, :line)
    # An action: its Permission, how far it stands (standing), the questions near it, and the markers of its cases by
    # name. A case of an action that a question holds is not expected to be named.
    Tried = Data.define(:perm, :standing, :questions, :markers) do
      def name     = perm.doing.name
      def cases    = perm.cases
      def named    = cases.select { markers.key?(it.name) }
      def held?    = questions.any?
      def readings = perm.readings.size
      def unusable = (perm.unspelled + perm.clashed).size   # cases under names that cannot be used
    end
    # The name of a case that the spec does not have, though it starts with an action and an actor or role of it;
    # twin is the case of the other verdict, when the spec has that one.
    Twisted = Data.define(:name, :action, :twin, :markers)
    # The questions about an action (own), and by name those about what it acts on, its conditions and who acts.
    Near = Data.define(:own, :around) do
      def more = around.values.flatten(1).uniq(&:object_id)   # each question once
      def all  = own + more
    end

    # Each scenario with the markers that name it. The answer of covered from the tests, the one from names given and
    # the document of data all count from here.
    def sought(markers)
      at = markers.group_by(&:name)
      lines(:scenario).map do
        Sought.new(line: it, usable: it.name.to_s.match?(Case::SPELLED), markers: at.fetch(it.name, []))
      end
    end

    def coverage(found)
      at      = found.scenarios.group_by(&:name)
      sought  = sought(found.scenarios)
      strangers = at.except(*sought.select(&:usable).map { it.line.name }).map do |name, markers|
        known = known_as(name)
        Stranger.new(name:, known:, near: (Vademecum.near(name, names(:scenario)) unless known), markers:)
      end
      at      = found.cases.group_by(&:name)
      actions = lines(:action).map do |doing|
        perm = permission(doing)
        Tried.new(perm:, standing: standing(doing.name), questions: questions_near(doing).all,
                  markers: at.slice(*perm.cases.map(&:name)))
      end
      Covered.new(found:, scenarios: sought, strangers:, actions:, twisted: twisted(actions, at))
    end

    # What a name of the spec is, and where it is said; nil when the spec does not know it.
    def known_as(name)
      line = intro(name)
      return Known.new(sort: line.word, entity: nil, line:) if line

      locals(name).first&.then { Known.new(sort: it.sort, entity: it.owner, line: it.line) }
    end

    def questions_near(doing)
      own   = questions_about(doing.name)
      names = [*reached([doing]), *permits(doing).flat_map(&:who),
               *Vademecum.atoms([*permits(doing), *nevers(doing)].map { [it.ifs, it.unlesses] }).grep(Symbol)].uniq
      Near.new(own:, around: names.to_h do |name|
        [name, questions_about(name).reject { |asked| own.any? { it.equal?(asked) } }]
      end.reject { |_, asked| asked.empty? })
    end

    private
      # A scenario is its own one part; a journey's parts are its scenarios, in order.
      def parts_of(line) = line.word == :scenario ? [line] : Vademecum.list(line.opts[:through]).map { intro(it) }

      # What a scenario or a journey touches: itself and its hero, a journey's scenarios and their heroes, whoever takes
      # a step, the actions of the steps, the thing each of them acts on, and the names inside those things. Not what
      # their effects create, change or delete: what stands along the way is about what the steps do.
      def touched_by(line, parts)
        steps = parts.flat_map { inner(it, :step) }
        [*line.args.first(2), *parts.flat_map { [it.name, it.args[1]] }, *steps.map { it.args[0] },
         *reached(doings_of(line))].uniq
      end

      # The actions, the things they act on, and the names inside those things.
      def reached(doings)
        things = doings.map { thing_of(it) }.uniq
        [*doings.map(&:name), *things, *locals.select { things.include?(it.owner) }.map(&:name)]
      end

      # A step taken for one kind or state (if: :open) leaves out what is said only for another (if: :direct), and
      # what is said except when (unless:) only where the step chose every condition of it: under unless: a list means
      # all its conditions at once, and a sentence is never chosen.
      def beside?(ifs, unlesses, step, doing)
        chosen = Vademecum.list(step.opts[:if]).grep(Symbol)
        thing  = thing_of(doing)
        except = Vademecum.list(unlesses)
        Vademecum.list(ifs).grep(Symbol).any? do |said|
          chosen.any? { said != it && family(thing, said) && family(thing, said) == family(thing, it) }
        end || (except.any? && except.all? { chosen.include?(it) })
      end

      # Anything whose first part is no action, or whose second is no actor or role, is not a case's name.
      def twisted(actions, at)
        known = actions.flat_map { |action| action.cases.map(&:name) }
        doers, whos = names(:action).map(&:to_s), names(:actor, :role).map(&:to_s)
        at.except(*known).filter_map do |name, markers|
          action, who, *, verdict = parts = name.split(Case::JOIN)
          next unless doers.include?(action) && whos.include?(who)

          twin = [*parts[...-1], (Case::VERDICTS.values - [verdict]).first].join(Case::JOIN)
          Twisted.new(name:, action:, twin: (twin if known.include?(twin)), markers:)
        end
      end
  end
end
