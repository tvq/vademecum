# frozen_string_literal: true

module Vademecum
  # Diagrams as text, derived from the spec and never drawn by hand. The text is Mermaid, which GitHub and GitLab
  # render inside Markdown: the pictures need no build step and are drawn again whenever the spec changes. What a
  # drawing shows is worked out once (scene_of, legs_of, life_of, chart_of, grid) and only then written as Mermaid;
  # sketch.rb writes the same as plain text.
  class Book
    DRAWINGS = %i[scenario states map].freeze
    SHOWN    = 5   # effects listed under one step of a drawn scenario

    # A scenario: the actors who take a step (the hero last, next to the system), the system, the outside services
    # it calls, and its steps.
    Scene = Data.define(:people, :system, :outside, :steps)
    # One step: who takes it; the action, nil for a step outside the system; what the arrow says, or the step's own
    # words; the outside service the action goes through; the calls to outside services, [service, what it is told];
    # the first SHOWN of the other effects; how many more there are.
    Exchange = Data.define(:who, :action, :text, :via, :calls, :said, :more)
    # The life of an entity: its states, where it starts (the initial state first), the moves [from, to, label] with
    # from nil for any state, and the states nothing leads to.
    Life = Data.define(:states, :starts, :moves, :lost)
    # What lives where: [area or nil, [[entity, what lives in it when it is a place, else nil]]], and the ties
    # [from, to, label, dotted].
    Chart = Data.define(:areas, :ties)

    # One diagram as bare Mermaid text; with no kind, every diagram of the spec as one Markdown document.
    def draw(kind = nil, name = nil)
      return album unless kind

      line = subject(kind, name)
      case kind
      when :scenario then line.word == :journey ? strip(line) : sequence(line)
      when :states   then life(line)
      when :map      then chart(line)
      end
    end

    private
      # What a drawing of a kind is of: a scenario or a journey; an entity; the product (nil), an area or a place.
      def subject(kind, name)
        case kind
        when :scenario then known!(name, names(:scenario, :journey), "a scenario or a journey")
        when :states   then known!(name, names(*ENTITY), "an actor, a place or a thing")
        when :map      then name && known!(name, names(:area, :place), "an area or a place")
        end
      end

      # A scenario: who asks the system for what, in order, and what follows each time. The hero stands next to the
      # system, the other actors to the left, outside services to the right.
      def scene_of(scenario)
        steps   = inner(scenario, :step)
        doings  = steps.map { it.args[1] }.grep(Symbol).map { intro(it) }
        outside = doings.flat_map { [it.opts[:via], *effects(it).map { |effect| effect.opts[:via] }] }.compact.uniq
        people  = [*(steps.map { it.args[0] }.uniq - [scenario.args[1]]).reverse, scenario.args[1]]
        Scene.new(people:, system: lines(:product).first.name, outside:, steps: steps.map { exchange(it, scenario) })
      end

      # One step: the request, the calls to outside services, and what follows. A long list of effects is cut after
      # SHOWN lines, those of the scenario's own area first; `scenario NAME` prints all of them.
      def exchange(step, scenario)
        who, action = step.args
        unless action.is_a?(Symbol)
          return Exchange.new(who:, action: nil, text: step.text, via: nil, calls: [], said: [], more: 0)
        end

        doing = intro(action)
        kind  = step.opts[:if] && " (#{Vademecum.list(step.opts[:if]).join(", ")})"
        told  = ->(effect) { "#{effect.text}#{when_text(effect, doing)}" }
        after = effects(doing).reject { beside?(it.opts[:if], it.opts[:unless], step, doing) }
        calls, said = after.partition { it.opts[:via] }
        said  = said.sort_by.with_index { |effect, i| [effect.area == scenario.area && !effect.within ? 0 : 1, i] }
        Exchange.new(who:, action:, text: "#{action}#{kind}: #{doing.text}#{" — #{step.text}" if step.text}",
                     via: doing.opts[:via], calls: calls.map { [it.opts[:via], told.(it)] },
                     said: said.first(SHOWN).map(&told), more: [said.size - SHOWN, 0].max)
      end

      # A journey: its scenarios in order, each with its steps as [who, what, action or nil outside the system].
      def legs_of(journey)
        Vademecum.list(journey.opts[:through]).map { intro(it) }.map do |part|
          [part, inner(part, :step).map do |step|
            who, action = step.args
            action.is_a?(Symbol) ? [who, intro(action).text, action] : [who, step.text, nil]
          end]
        end
      end

      # The life of an entity: its states, what it starts as, and the actions and events that move it. A move that
      # names no from: starts where its condition says the entity is (`if: :state` when the action is about this
      # entity, `if: { entity: :state }` when it is about another one), otherwise in any state, so it is drawn once,
      # from a box that stands for all of them. None without states.
      def life_of(entity)
        states = locals.select { it.owner == entity.name && it.sort == :state }.map(&:name)
        return if states.empty?

        moves = lines(:action, :event, :effect).select { it.opts[:changes] == entity.name && it.opts[:to] }
        edges = moves.flat_map do |line|
          doing = line.word == :effect ? (line.within || intro(line.name)) : line
          conds = Vademecum.list(line.opts[:if])
          own   = thing_of(doing) == entity.name ? conds.grep(Symbol) : []
          given = (own + conds.grep(Hash).flat_map { Vademecum.list(it[entity.name]) }) & states
          froms = line.opts[:from] ? Vademecum.list(line.opts[:from]) : given
          label = "#{doing.name}#{" (event)" if doing.word == :event}"
          (Vademecum.list(line.opts[:to]) & states).flat_map do |to|
            (froms.empty? ? [nil] : froms).map { [it, to, label] }
          end
        end
        first   = initial(inner(entity, :states).find { life?(it) })
        other   = (born(entity) & states) - [first]
        reached = [first, *other, *moves.flat_map { Vademecum.list(it.opts[:to]) }]
        Life.new(states:, starts: [first, *other], moves: edges.uniq, lost: states - reached)
      end

      def stateless(entity) = "not stated: :#{entity.name} has no states"

      # What lives where, whose it is and what it has: the whole product, one area or one place. A place is a box
      # around what lives in it; an area is a box around its places and around its things that live nowhere.
      def chart_of(scope)
        all   = lines(*ENTITY)
        homes = scope&.word == :area ? lines(:place).select { it.area == scope.name }.map(&:name) : [scope&.name]
        mine  = all.select { scope.nil? || it.area == scope.name || homes.include?(place_of(it.name)) }
        edges = mine.flat_map { ties(it) }
        shown = all.select { |line| mine.include?(line) || edges.any? { it[1] == line.name } }
        shown |= shown.filter_map { place_of(it.name) }.map { intro(it) }
        placed = ->(place) { shown.select { it.word != :place && place_of(it.name) == place.name } }
        areas  = shown.reject { place_of(it.name) && it.word != :place }.group_by(&:area)
        Chart.new(areas: areas.map { |area, found| [area, found.map { [it, (placed.(it) if it.word == :place)] }] },
                  ties: edges.uniq)
      end

      # The lines that leave an entity: the thing it lives in (when that is no place), whose it is, what it has.
      def ties(line)
        home = Vademecum.list(line.opts[:in]).reject { sort(it) == :place }.map { [line.name, it, "in", false] }
        of   = Vademecum.list(line.opts[:of]).map { [line.name, it, "of", true] }
        has  = inner(line).select { %i[one many].include?(it.word) && target(it) }
          .map { [line.name, target(it), [it.word, *(it.name if it.text)].join(" "), false] }
        open = inner(line, :accessed_by).reject { it.opts[:through] }
          .flat_map { |door| door.args.map { [it, line.name, "belongs", true] } }
        [*home, *of, *has, *open].select { |_, to, *| intro(to) }
      end

      # Who may do what: one column per actor or role, one row per action, [action, cells] with a cell "yes", "if" or
      # empty. The conditions are in `who ACTION`.
      def grid
        columns = lines(:actor).flat_map { roles(it.name).empty? ? [it.name] : roles(it.name) }
        rows = lines(:action).map do |doing|
          [doing, columns.map do |who|
            mine = permits(doing).select { (it.who & lineage(who)).any? }
            mine.empty? ? "" : (mine.any? { it.ifs.empty? && it.unlesses.empty? } ? "yes" : "if")
          end]
        end
        [columns, rows]
      end

      # The entities that have states, in the order of the spec.
      def living = lines(*ENTITY).select { |line| locals.any? { it.owner == line.name && it.sort == :state } }

      def sequence(scenario)
        scene  = scene_of(scenario)
        system = scene.system
        ["sequenceDiagram", *scene.people.map { "  actor p_#{it} as #{it}" }, "  participant p_#{system} as #{system}",
         *scene.outside.map { "  participant p_#{it} as #{it}" },
         *scene.steps.flat_map { arrows(it, system) }].join("\n")
      end

      # One step: the request, the calls to outside services, and one note with what follows.
      def arrows(step, system)
        return ["  Note over p_#{step.who}: #{mermaid(step.text)}"] unless step.action

        note = [*step.said.map { "• #{mermaid(it)}" },
                *("… and #{step.more} more: about #{step.action}" if step.more > 0)]
        ["  p_#{step.who}->>p_#{system}: #{mermaid(step.text)}",
         *("  p_#{system}->>p_#{step.via}: #{step.via}" if step.via),
         *step.calls.map { |to, text| "  p_#{system}->>p_#{to}: #{mermaid(text)}" },
         *("  Note right of p_#{system}: #{note.join("<br/>")}" unless note.empty?)]
      end

      # A journey: its scenarios in order, each with its steps.
      def strip(journey)
        legs  = legs_of(journey)
        boxes = legs.each.with_index(1).flat_map do |(part, steps), i|
          shapes = steps.each_with_index.map do |(who, what, action), j|
            text = mermaid("#{who}: #{what}")
            ["j_#{part.name}_#{j}", action ? %(["#{text}"]) : %((["#{text}"]))]
          end
          [%(  subgraph g_#{part.name}["#{i}. #{mermaid("#{part.name}: #{part.text}")}"]), "    direction TB",
           *shapes.map { |id, shape| "    #{id}#{shape}" },
           *shapes.map(&:first).each_cons(2).map { "    #{_1} --> #{_2}" },
           "  end"]
        end
        ["flowchart LR", *boxes, *legs.map { it[0].name }.each_cons(2).map { "  g_#{_1} --> g_#{_2}" }].join("\n")
      end

      def life(entity)
        return stateless(entity) unless (life = life_of(entity))

        ["stateDiagram-v2", *life.states.map { %(  state "#{it}" as s_#{it}) },
         *(%(  state "any state" as any) if life.moves.any? { it[0].nil? }), *life.starts.map { "  [*] --> s_#{it}" },
         *life.moves.map { |from, to, label| "  #{from ? "s_#{from}" : "any"} --> s_#{to}: #{label}" },
         *life.lost.map { "  note right of s_#{it}: nothing leads here" }].join("\n")
      end

      def chart(scope = nil)
        map = chart_of(scope)
        box = lambda do |place, inside|
          [%(  subgraph n_#{place.name}["#{place.name}"]), *inside.map { "  #{node(it)}" }, "  end"]
        end
        ["flowchart LR",
         *map.areas.flat_map do |area, found|
           body = found.flat_map { |line, inside| line.word == :place ? box.(line, inside) : [node(line)] }
           area ? [%(  subgraph a_#{area}["#{area}"]), *body.map { "  #{it}" }, "  end"] : body
         end,
         *map.ties.map do |from, to, label, dotted|
           %(  n_#{from} #{dotted ? "-." : "--"} "#{label}" #{dotted ? ".->" : "-->"} n_#{to})
         end].join("\n")
      end

      def node(line)
        return %(  n_#{line.name}["#{line.name}"]) unless line.word == :actor

        played = roles(line.name)
        %(  n_#{line.name}(["#{[line.name, *("as #{played.join(", ")}" if played.any?)].join("<br/>")}"]))
      end

      def matrix
        columns, rows = grid
        ["| area | action | | #{columns.join(" | ")} |", "|---|---|---|#{"---|" * columns.size}",
         *rows.map { |doing, cells| "| #{doing.area} | `#{doing.name}` | #{doing.text} | #{cells.join(" | ")} |" }]
      end

      # Every diagram of the spec as one Markdown document.
      def album
        product = lines(:product).first
        fence   = ->(text) { ["```mermaid", text, "```", ""] }
        stories = lines(:scenario).group_by(&:area).flat_map do |area, found|
          ["### #{area || "across areas"}", "",
           *found.flat_map { ["#### #{it.name}", "", "As #{it.args[1]}: #{it.text}", "", *fence.(sequence(it))] }]
        end
        trips = lines(:journey).flat_map { ["### #{it.name}", "", "As #{it.args[1]}: #{it.text}", "", *fence.(strip(it))] }
        ["# #{product.name}: diagrams", "",
         "Drawn from the spec by `draw`. Do not edit this file: change the spec and draw again.", "",
         "## Map", "", "What lives where, whose it is and what it has.", "", *fence.(chart),
         "## Who may do what", "",
         "`yes`: no condition of its own. `if`: only under a condition. Empty: never. The conditions, the `never` " \
         "lines and the gate of the place are in `who ACTION`.", "", *matrix, "",
         *(["## States", "", *living.flat_map { ["### #{it.name}", "", *fence.(life(it))] }] if living.any?),
         "## Scenarios", "", *stories,
         *(["## Journeys", "", *trips] if trips.any?)].join("\n")
      end

      # Text that Mermaid shows as written: no quote, semicolon or hash to end the label early, long lines broken.
      def mermaid(text)
        clean = text.to_s.gsub(/[#;"]/, "#" => "#35;", ";" => "#59;", '"' => "#quot;")
        clean.split.each_with_object([+""]) do |word, rows|
          fits = rows.last.empty? || rows.last.size + word.size < 44
          fits ? rows.last << (rows.last.empty? ? "" : " ") << word : rows << +word
        end.join("<br/>")
      end
  end
end
