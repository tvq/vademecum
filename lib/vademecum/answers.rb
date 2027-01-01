# frozen_string_literal: true

module Vademecum
  # Answers to vademecum. Three kinds: what the spec says; "not stated" (the name is there, nothing is said about
  # this); Unknown, raised when the name is not in the spec at all: whoever asked must not guess. A sentence of the spec
  # stands on one line in each, as in a drawing (flat); a quoted statement stays as the spec writes it.
  class Book
    DOES = { creates: "creates", reads: "reads", changes: "changes", deletes: "deletes", on: "acts on" }.freeze
    WHO  = { creates: "Who creates it", reads: "Who reads it", changes: "Who changes it", deletes: "Who deletes it",
             on: "Other actions on it (on:)" }.freeze
    NOUN = { kind: "kind", state: "state", feature: "feature", value: "value of a feature", flag: "flag",
             info: "information", link: "link" }.freeze

    def summary
      "The spec loads and is consistent: files #{files.size}, statements #{said.size}, names #{@intro.size}, " \
        "names in entities #{@local.size}.\nGaps: #{gaps.size}; a question about the same name stands next to " \
        "#{gaps.count { asked(it).any? }} of them. Details: vademecum gaps DIR.\n#{waiting} What waits: vademecum " \
        "status DIR."
    end

    # Everything about a name: what it is, its block, who does what to it, what is said about it, who mentions it.
    def about(name)
      return ":#{name} — #{FIXED_SAID.fetch(name)}" if FIXED.include?(name)
      return about_local(name) if !@intro.key?(name) && locals(name).any?

      first = known!(name, @intro.keys + locals.map(&:name), "a name in the spec")
      return overview(first) if first.word == :product

      out = [headline(first, *hero_and_scenarios(first)),
             *inner(first).reject { %i[allow never].include?(it.word) }.map { "    #{it}" }]
      out += [*starts(first), *entity_lines(name)] if ENTITY.include?(first.word)
      if first.word in :action | :event
        out += [*who(name).lines.drop(headline(first).lines.size).map(&:chomp), *elsewhere(first)]
      end
      out << "  is also: #{syms(lineage(name).drop(1))}" if first.word == :role
      [*out, *said_about(name), *mentions(name, [first, *inner(first)])].join("\n")
    end

    # The product roughly: what it is, who uses it, what stands outside, its areas and the journeys through it; the
    # rules, limits and questions about the product, and the questions about no name at all.
    def overview(product)
      count = ->(word, area) { lines(word).count { it.area == area } }
      row = ->(line, more = nil) { "    :#{line.name} — #{flat(line.text)}#{" (#{more})" if more}" }
      actors = lines(:actor).map do |actor|
        row.(actor, (roles(actor.name).any? ? "roles: #{syms(roles(actor.name))}" : nil))
      end
      areas = lines(:area).map do |area|
        row.(area, "#{area.below}: actions #{count.(:action, area.name)}, " \
                   "scenarios #{count.(:scenario, area.name)}, questions #{count.(:question, area.name)}")
      end
      trips = lines(:journey).map do
        row.(it, "as :#{it.args[1]}; scenarios: #{syms(Vademecum.list(it.opts[:through]))}")
      end
      loose = lines(:question).select { Vademecum.list(it.opts[:about]).empty? }
      progress, drafts = marked(:in_progress).size, marked(:draft).size
      [headline(product), "Who:", *actors, "From outside:", *lines(:external).map { row.(it) },
       "Areas:", *(areas.empty? ? ["    none: the whole stands in one file"] : areas),
       "Journeys through the product:", *(trips.empty? ? ["    not stated"] : trips), *said_about(product.name),
       *(["Questions without about:", *loose.map { "    #{it}" }] if loose.any?),
       "In numbers: actions #{lines(:action).size}, scenarios #{lines(:scenario).size}" \
       "#{" (in progress #{progress}, drafts #{drafts})" if (progress + drafts).positive?}, " \
       "rules #{lines(:rule).size}, limits #{lines(:limit).size}, questions #{lines(:question).size}, " \
       "gaps #{gaps.size}."].join("\n")
    end

    def who(name)
      doing = known!(name, names(:action, :event), "an action or an event")
      head = [headline(doing), "  #{does(doing)}"]
      return [*head, "Nobody: this is an event, it happens by itself, without anybody's action."].join("\n") if
        doing.word == :event

      rows = permits(doing).flat_map do |permit|
        permit.who.map { [label(it), conditions_and_reasons(permit, doing), permit.line] }
      end
      [*head, "Who may:", *table(rows), *nevers_table(never_rows(doing)),
       "Nobody else: whoever by: or allow does not name is not allowed."].join("\n")
    end

    def may(name)
      first = known!(name, names(:actor, :role), "an actor or a role")
      mine = lineage(name)
      doings = lines(:action).select { |doing| permits(doing).any? { (it.who & mine).any? } }
      rows = doings.flat_map do |doing|
        permits(doing).select { (it.who & mine).any? }.map do |permit|
          as = (permit.who & mine).first.then { it == name ? "" : " (as :#{it})" }
          [":#{doing.name}", "#{does(doing)}; #{phrase(permit, doing)}#{as}#{reasons(permit.line)}", permit.line]
        end
      end
      settings = lines(:setting).select { (Vademecum.list(it.opts[:by]) & mine).any? }.map(&:name)
      [headline(first), *("  is also: #{syms(mine.drop(1))}" if mine.size > 1),
       *("  acts in the roles: #{syms(roles(name))}; ask about a role" if roles(name).any?),
       *(["May (what is not here is not allowed):", *table(rows)] if rows.any?),
       *("Actions: none. Whoever by: or allow does not name is not allowed." if rows.empty? && roles(name).empty?),
       *nevers_table(doings.flat_map { never_rows(it, ":#{it.name}") }),
       *("Sets: #{syms(settings)}" if settings.any?)].join("\n")
    end

    # A scenario as a story; a journey as its scenarios in order. Then what happens by itself to what the story touches,
    # and what is said and asked about any of it along the whole way; last, how many questions are about the whole.
    def scenario(name)
      line = known!(name, names(:scenario, :journey), "a scenario or a journey")
      parts = parts_of(line)
      steps = parts.each.with_index(1).flat_map do |part, i|
        story = steps_of(part)
        tag = " (status: :#{mark(part)})" if mark(part)
        line.word == :scenario ? story : ["#{i}. :#{part.name}#{tag}: #{flat(part.text)} (#{part.at})",
                                          *story.map { "   #{it}" }]
      end
      along(line) => { events:, rules:, questions: asked }
      product = lines(:product).first.name
      whole = lines(:question).count { Vademecum.list(it.opts[:about]).then { it.empty? || it.include?(product) } }
      areas = areas_of(line)
      [headline(line), "  areas: #{areas.empty? ? "the whole product" : syms(areas)}",
       "Story: as :#{line.args[1]} (#{flat(intro(line.args[1])&.text)}) I want #{flat(line.text)}.",
       line.word == :scenario ? "Steps:" : "Scenarios in order:", *steps,
       "Events along the way (#{events.size}):",
       *events.flat_map do |event|
         ["   :#{event.name}: #{flat(event.text)}; #{does(event)}", *effects(event).map { then_line(it, event) }]
       end,
       "Rules and limits along the way (#{rules.size}):", *rules.map { "    #{it}" },
       "Questions along the way (#{asked.size}):",
       *asked.flat_map { ["    #{flat(it.text)}   (#{it.at})", *answer_lines(it).map { |line| "      #{line}" }] },
       *("Questions about the whole product (#{whole}): vademecum about #{product}" if whole.positive?)].join("\n")
    end

    # Where a rule comes from: a sentence as it is written, or as the block shows it; anything else as the spec writes
    # it.
    def source(rule)
      Vademecum.list(rule.opts[:source]).map do |one|
        next Vademecum.literal(one) unless one.is_a?(String)

        block_given? ? yield(one) : one
      end.join(", ")
    end

    # Where things stand: how many questions are open, and which scenarios the system does not do yet. The questions
    # stand in the order in which they hold work up: along the way of a scenario in progress, along the way of a draft,
    # the others; each names the marked scenarios it stands along the way of, and has its answer recommended or assumed
    # under it, with why. Those with assumed: come first, apart: the code already does what each says. Each marked
    # scenario with the number of questions along its way, as its story counts them. Whether a scenario in progress is
    # finished, the tool cannot tell: it only reads the spec.
    def status
      waits => { progress:, drafts:, assumed:, questions: }
      gaps_line = "Gaps: #{gaps.size}. Details: vademecum gaps DIR."
      if [progress, drafts, assumed, questions].all?(&:empty?)
        return [waiting, "Nothing waits: no question is open, and the system does every scenario.", gaps_line]
               .join("\n")
      end

      row = ->(it) { "  :#{it.line.name}, as :#{it.line.args[1]} — #{flat(it.line.text)}; questions along the " \
                     "way (#{it.questions.size})   (#{it.line.at})" }
      shown = lambda do |asked|
        on  = { "in progress" => asked.progress, "draft" => asked.drafts }.reject { |_, names| names.empty? }
        tag = "[#{on.map { |kind, names| "#{kind} #{syms(names)}" }.join("; ")}] " if on.any?
        ["  #{tag}#{asked_line(asked.line)}", *answer_lines(asked.line).map { "      #{it}" }]
      end
      out = [waiting]
      out += ["", "Assumed without the owner (#{assumed.size}): something is built on each. Confirm it, or say what " \
                  "holds instead.", *assumed.flat_map(&shown)] if assumed.any?
      out += ["", "Questions (#{questions.size}):", *questions.flat_map(&shown)] if questions.any?
      out += ["", "Scenarios in progress (#{progress.size}): #{meaning(:in_progress)}", *progress.map(&row),
              "Whether one of them is finished, the tool cannot tell: the tracker or the owner can. " \
              "#{move(:in_progress, "its line")}"] if progress.any?
      out += ["", "Drafts (#{drafts.size}): #{meaning(:draft)}", *drafts.map(&row),
              move(:draft, "its line")] if drafts.any?
      [*out, "", gaps_line].join("\n")
    end

    def gaps_report
      out = ["Gaps: #{gaps.size}; a question about the same name stands next to #{gaps.count { asked(it).any? }} of " \
             "them. These are not errors: here the spec is silent. A statement in the spec closes a gap; whether the " \
             "question is about this very gap is for a person to judge."]
      gap_kinds.each do |kind|
        found = kind.found
        out << "" << "#{kind.label} (#{found.size})#{found.empty? ? ": none" : ":"}"
        found.each do |gap|
          out << "  :#{gap.name} — #{gap.detail}   (#{gap.line.at})"
          out.concat(asked(gap).flat_map do |question|
            ["      question about this name: #{flat(question.text)}   (#{question.at})",
             *answer_lines(question).map { "        #{it}" }]
          end)
        end
      end
      out.join("\n")
    end

    # covered with names: their share of the scenarios, counted as if a test file named each of them.
    def covered(*tested)
      all = names(:scenario)
      (tested - all).each { raise Vademecum.unknown(it, all, "a scenario") }
      sought = sought(tested.map { Tests::Marker.new(name: it, file: nil, line: nil) })
      left  = sought.reject(&:named?).map { it.line.name }
      areas = sought.group_by { it.line.area }
        .map { |area, its| "  #{area ? ":#{area}" : "without an area"}: #{its.count(&:named?)}/#{its.size}" }
      trips = lines(:journey).map do |trip|
        missing = Vademecum.list(trip.opts[:through]).select { left.include?(it) }
        "  :#{trip.name}: #{missing.empty? ? "all covered" : "missing #{syms(missing)}"}"
      end
      done  = all.size - left.size
      share = all.empty? ? 0 : (100.0 * done / all.size).round
      ["Scenarios covered: #{done} of #{all.size} (#{share}%).", *areas, "Journeys:", *trips,
       *("Not covered: #{syms(left)}" if left.any?)].join("\n")
    end

    # covered without names: the names that the test files carry (found, the values Tests.walk returns), set against
    # the scenarios and their marks, and against the permission cases and the questions that hold them. It says what it
    # knows, that a test file names something, and never that anything is tested or passes.
    def covered_by(found)
      facts = coverage(found)
      read  = found.read.positive?
      rows  = [*files_read(found),
               *([["", "A name on a file that was not read is not counted below."]] if not_read(found).any?),
               *scenarios_named(facts, read), *cases_named(facts, read), *nameless(facts),
               ["", "The tool reads names: it does not run a test, and cannot tell whether a test under a name " \
                    "passes or tests what the name says."]]
      rows.flat_map { |lead, text, indent| fit(lead, text, indent || lead.size + 4) }.join("\n")
    end

    # Statements per word and per file.
    def stats
      columns = @below.values.map { it.delete_suffix(".rb") }
      width = WORDS.map(&:size).max
      per = said.group_by(&:file)
      row = lambda do |label, test|
        cells = files.zip(columns).map { |file, col| per.fetch(file, []).count(&test).to_s.rjust(col.size) }
        [label.ljust(width), *cells.map { it.sub(/(?<= |\A)0\z/, ".") }, said.count(&test).to_s.rjust(5)].join(" ")
      end
      [["word".ljust(width), *columns, "total"].join(" "),
       *WORDS.map { |word| row.(word.to_s, ->(line) { line.word == word }) }, row.("total", ->(_) { true })].join("\n")
    end

    private
      def syms(names) = names.map { ":#{it}" }.join(", ")
      def either(names) = Vademecum.either(Vademecum.list(names).map { ":#{it}" })   # ":a, :b or :c"
      def label(who)  = heirs(who).empty? ? ":#{who}" : ":#{who} (also #{syms(heirs(who))})"

      # The name, the word and the sentence, then (more) what the caller adds, then the rest of the header in words: who
      # sets a setting, how much a limit is, where a rule comes from, what the statement is about and why.
      def headline(line, *more)
        place = " in the area :#{line.area}" if line.area && line.word != :area
        about = Vademecum.list(line.opts[:about])
        [":#{line.name} — #{line.word}#{place} (#{line.at})", "  #{flat(line.text)}", *mark_line(line), *more,
         *("  #{set(line)}" if line.word == :setting), *("  amount: #{amount(line)}" if line.word == :limit),
         *("  source: #{source(line) { flat(it) }}" if line.opts.key?(:source)),
         *("  about: #{syms(about)}" if about.any?),
         *("  because: #{flat(line.opts[:because])}" if line.opts[:because])].join("\n")
      end

      # The mark of a scenario (status:), nil for one the system does, and the scenarios that carry a given mark.
      def mark(line)    = (line.opts[:status] if line.word == :scenario)
      def marked(which) = lines(:scenario).select { it.opts[:status] == which }

      # A mark with what it means; the edit that moves it on, at the line given. Said here only, for the story of one
      # scenario and for status alike.
      def meaning(mark) = "status: :#{mark} — #{MARKS.fetch(mark)}."
      def move(mark, where)
        mark == :draft ? "Once the owner has agreed to build it, write status: :in_progress at #{where}." :
                         "Once the system does it, take status: off at #{where}."
      end

      # Under the sentence of a marked scenario: its mark, what it means and the edit that moves it on. None unmarked.
      def mark_line(line) = mark(line)&.then { "  #{meaning(it)} #{move(it, line.at)}" }

      # The first line of status, and one line of check. Of the open questions, how many carry an answer, by its kind,
      # where there are any. It counts statements: a question said twice on one line counts twice, though waits lists it
      # once when it is along the way of a marked scenario.
      def waiting
        questions = lines(:question)
        labels = { assumed: "assumed without the owner", recommended: "with a recommendation" }
        kinds = labels.filter_map do |key, label|
          found = questions.count { it.opts.key?(key) }
          "#{label} #{found}" if found.positive?
        end
        "Open questions: #{questions.size}#{" (#{kinds.join(", ")})" if kinds.any?}. Scenarios in progress: " \
          "#{marked(:in_progress).size}. Drafts: #{marked(:draft).size}."
      end

      # A question in status: the question, what it is about, where it stands.
      def asked_line(question)
        product = lines(:product).first.name
        about = Vademecum.list(question.opts[:about]).map { it == product ? ":#{it} (the product)" : ":#{it}" }
        "#{flat(question.text)}   #{about.empty? ? "without about:" : "about #{about.join(", ")}"}   (#{question.at})"
      end

      # Under a question wherever one is printed with its text (status, scenario, gaps, cases; about quotes the whole
      # statement): its answer recommended or assumed, and why that answer. None for a question without either: there
      # because: is shown by about alone.
      def answer_lines(question)
        key = OPTIONS.fetch(:question).find { question.opts.key?(it) }
        return [] unless key

        ["#{key}: #{flat(question.opts[key])}",
         *("because: #{flat(question.opts[:because])}" if question.opts[:because])]
      end

      # How much a limit is, and per how long, in words: "3 requests per 15 minutes", "0.5 hours per 1 day".
      def amount(limit)
        per = Vademecum.list(limit.opts[:per])
        [quantity(*limit.args[2..]), *("per #{quantity(*per)}" if per.any?)].join(" ")
      end
      def quantity(count, unit)
        number = count.is_a?(Rational) ? Vademecum.exact(count) : count   # 1r is 1
        "#{number} #{count == 1 ? unit.to_s.sub(/ies\z/, "y").chomp("s") : unit}"   # 1 day, 1 query, 2 days
      end

      # The hero of a scenario or a journey, and the scenarios a journey goes through, in the manner of the overview.
      def hero_and_scenarios(line)
        return [] unless line.word in :scenario | :journey

        ["  as :#{line.args[1]}#{"; scenarios: #{syms(Vademecum.list(line.opts[:through]))}" if line.word == :journey}"]
      end

      # Why, and what it is about, for a line without a name of its own (allow, never, effect, step):
      # "; because X; about :x". A named statement says them under its headline.
      def reasons(line)
        return "" if NAMING.include?(line.word)

        about = Vademecum.list(line.opts[:about])
        "#{"; because #{flat(line.opts[:because])}" if line.opts[:because]}" \
          "#{"; about #{syms(about)}" if about.any?}"
      end
      def conditions_and_reasons(permit, doing) = "#{phrase(permit, doing)}#{reasons(permit.line)}"

      # Who sets a setting and what it is before anybody does; "not stated" where the spec does not say.
      def set(setting)
        by = Vademecum.list(setting.opts[:by])
        "set by: #{by.empty? ? "not stated" : syms(by)}; " \
          "default: #{setting.opts.key?(:default) ? Vademecum.literal(setting.opts[:default]) : "not stated"}"
      end

      # Where an entity starts: the initial state and the initial value of each feature (the first one listed, or the
      # one that a starts_as without a condition names), every starts_as with a condition, and what an action that
      # creates it says the new one is, where that is not the initial one.
      def starts(entity)
        lists = inner(entity, :states)
        shown = lists.map { life?(it) ? ":#{initial(it)}" : ":#{initial(it)} (feature :#{it.name})" }
        said = ->(condition) { condition_text(condition, entity, entity.name) }
        other = inner(entity, :starts_as).reject { bare?(it) }.map do |line|
          found = [*Vademecum.list(line.opts[:if]).map(&said), *except(line.opts[:unless], &said)]
          ":#{line.name} (#{found.join(", ")})"
        end
        made = created_as(entity).map { |value, maker| ":#{value} (:#{maker.name} may create it so)" }
        shown.empty? ? [] : ["Starts as: #{[*shown, *other, *made].join("; ")}"]
      end

      FIXED_SAID = { creator: "a word of the vocabulary, not a name of the spec: if: :creator means that whoever " \
                              "acts is the one who created this thing, that is, performed the action that creates " \
                              "it (creates:), directly or by an effect",
                     own: "a word of the vocabulary, not a name of the spec: if: :own means that whoever acts is the " \
                          "one whose thing it is (of:), or is that thing itself" }.freeze

      def known!(name, among, what)
        raise Vademecum.unknown(name, among, what) unless among.include?(name)

        intro(name) || locals(name).first.line
      end

      def table(rows)
        width = rows.map { it.first.size }.max.to_i
        rows.map { |label, text, line| "  #{label.ljust(width)}  #{text}   (#{line.at})" }
      end

      def nevers_table(rows) = rows.empty? ? [] : ["Never (wins over every by: and allow):", *table(rows)]

      def never_rows(doing, label = "never") = nevers(doing).map { [label, conditions_and_reasons(it, doing), it.line] }

      def does(doing)
        moves = doing.opts.slice(:from, :to).map { |key, state| "#{key} #{either(state)}" }
        via = doing.opts[:via] && "through :#{doing.opts[:via]}"
        [DOES[crud_of(doing)], ":#{thing_of(doing)}", *moves, *via].join(" ")
      end

      # The conditions of one possibility, spelled out, with the gate of the place where it happens.
      def phrase(permit, doing)
        return "no conditions" if always?(permit, doing)

        parts = own_conditions(permit, doing)
        if (place = gate_of(permit, doing))
          parts << (past_gate(permit, doing) || "only if they belong to :#{place}: #{door_text(place)}")
        end
        parts.join("; ")
      end

      # Those that the possibility itself says, one text each.
      def own_conditions(permit, doing)
        said = ->(condition) { condition_text(condition, doing) }
        permit.ifs.map(&said) + except(permit.unlesses, &said)
      end

      # That it holds also from outside the place whose gate the action has; nil when it does not say so.
      def past_gate(permit, doing)
        place = gate_of(permit, doing) if permit.also_outside
        "also if they do not belong to :#{place}" if place
      end

      def door_text(place)
        access = entry(place)
        access.opts[:through] ? "they have :#{access.opts[:through]}" : "they are #{either(access.args)}"
      end

      # A condition in words, as it is said of the thing of an action or event, or of an entity itself (starts_as).
      def condition_text(condition, doing, thing = thing_of(doing))
        case condition
        in String then "if #{flat(condition)}"
        in Symbol
          case sense(condition, thing).sort
          when :fixed
            if condition == :creator then "if they created it themselves (#{syms(makers(thing))})"
            elsif sort(thing) == :actor then "if it is about themselves"
            else "if :#{thing} is theirs (of:)"
            end
          when :setting then "if the setting :#{condition} is on"
          else "if #{"the new " if crud_of(doing) == :creates}:#{thing} is :#{condition}"
          end
        in Hash   # one condition
          "if #{at_once(condition.map { |other, is| ":#{other} is #{either(is)}" }, choice?(condition))}"
        end
      end

      # What holds at once, in words. Where there is a choice in it, a comma ends the choice before "and", so that it
      # reads one way: ":order is :paid or :void, and :till is :open".
      def at_once(said, choice) = said.join(choice ? ", and " : " and ")

      # Does a condition, or one of a list of them, leave a choice: another thing in one of several states?
      def choice?(condition)
        case condition
        in Hash  then condition.values.any? { Vademecum.list(it).size > 1 }
        in Array then condition.any? { choice?(it) }
        else false
        end
      end

      def short(line)
        return ":#{line.name} (event)" if line.word == :event
        return "effect of :#{doing_of(line).name}: “#{flat(line.text)}”" if line.word == :effect

        who = permits(line).map do |permit|
          said = [*own_conditions(permit, line), *past_gate(permit, line)]
          [*permit.who.map { ":#{it}" }, *(said.join("; ") if said.any?)].join(" ")
        end
        ":#{line.name} (#{who.join(" | ")})"
      end

      def entity_lines(name)
        home, whose = intro(name).opts.values_at(:in, :of).map { Vademecum.list(it) }
        out = [*("Where it lives (in:): #{syms(home)}" if home.any?),
               *("Whose it is (of:): #{either(whose)}" if whose.any?)]
        out += CRUD.map do |key|
          found = touching(key, name).map { short(it) }
          "#{WHO[key]}: #{found.empty? ? (key == :on ? "-" : "not stated") : found.join("; ")}"
        end
        place = place_of(name)
        held = held_by(name)
        linked = linked_to(name).map { ":#{it.within.name} (#{it.word} :#{it.name})" }
        [*out, *("Access: only those who belong to :#{place} (#{door_text(place)})" if place && place != name),
         *("These live in it or are its: #{syms(held.map(&:name))}" if held.any?),
         *("These point at it: #{linked.join(", ")}" if linked.any?)]
      end

      def elsewhere(doing)
        others = lines(:effect).select { !it.within && it.name == doing.name }
        others.map! { "    #{"[area :#{it.area}] " if it.area}#{it}" }
        others.empty? ? [] : ["Effects added in other areas:", *others]
      end

      def said_about(name)
        found = lines(:rule, :limit, :question).select { Vademecum.list(it.opts[:about]).include?(name) }
        found.empty? ? [] : ["Rules, limits and questions about :#{name}:", *found.map { "    #{it}" }]
      end

      # The lines that name it. A mark (status:) is no name of the spec, so it mentions nothing.
      def mentions(name, own)
        found = said.select do |line|
          !own.include?(line) && line.word != :question &&
            Vademecum.atoms([*line.args.drop(line.word == :step ? 0 : 1), *line.opts.except(:about, :status).values])
                     .include?(name)
        end
        found.map! { "    #{"[#{it.within.word} :#{it.within.name}] " if it.within}#{it}" }
        found.empty? ? [] : ["These mention :#{name}:", *found]
      end

      def about_local(name)
        out = locals(name).flat_map do |local|
          line = local.line
          text = line.sentences[name] || (line.text if line.name == name)
          [":#{name} — #{NOUN.fetch(local.sort)} in :#{local.owner} (#{line.at})",
           "  #{text ? flat(text) : "not stated what it means: it has no sentence"}", "    #{line}"]
        end
        leads = lines(:action, :event, :effect, :starts_as).select do |line|
          Vademecum.atoms(line.opts.slice(:to, :sets, :clears).values).include?(name) ||
            (line.word == :starts_as && line.name == name)
        end
        [*out, *(["These lead here or change it:", *leads.map { "    #{it}" }] if leads.any?), *said_about(name),
         *mentions(name, [*locals(name).map(&:line), *leads])].join("\n")
      end

      # Each step with its meaning, who may and when, when never, and what follows. Every line says why and what it is
      # about where its statement does.
      def steps_of(scenario)
        inner(scenario, :step).each.with_index(1).flat_map do |step, i|
          who, action = step.args
          note = "#{" — “#{flat(step.text)}”" if step.text}#{reasons(step)}"
          doing = taken(step) or next ["#{i}. :#{who}, outside the system#{note}"]
          kind = step.opts[:if] && " (#{Vademecum.literal(step.opts[:if])})"
          ["#{i}. :#{who} :#{action}#{kind}: #{flat(doing.text)}; #{does(doing)}#{note}",
           *permits_at(step).map { "     when: #{conditions_and_reasons(it, doing)}" },
           *nevers_at(step).map { "     never: #{conditions_and_reasons(it, doing)}" },
           *follows(step).map { then_line(it, doing) }]
        end
      end

      def then_line(effect, doing) = "     then: #{outcome(effect, doing)}"

      # One effect in words: what follows, in which of several states (to: with a list), under which conditions, why
      # and what it is about. The one wording of an effect for the story, the drawing, the sketch and the list under
      # a drawing.
      def outcome(effect, doing) = "#{flat(effect.text)}#{ends_in(effect)}#{when_text(effect, doing)}#{reasons(effect)}"

      # A single state is for the sentence to say, and about shows it; a choice between several is said here.
      def ends_in(effect)
        states = Vademecum.list(effect.opts[:to])
        states.size > 1 ? "; :#{thing_of(effect)} is then #{either(states)}" : ""
      end

      def when_text(effect, doing)
        said  = ->(condition) { condition_text(condition, doing) }
        found = [*Vademecum.list(effect.opts[:if]).map(&said), *except(effect.opts[:unless], &said)]
        found.empty? ? "" : " (#{found.join(", ")})"
      end

      # The conditions under unless:, each put into words by the block as after if:, as one exception: a list holds
      # all at once, so it reads "unless :order is :paid and the till is open". None: nothing.
      def except(conditions, &said)
        all = Vademecum.list(conditions)
        all.empty? ? [] : ["unless #{at_once(all.map(&said).map { it.delete_prefix("if ") }, choice?(all))}"]
      end

      # How far the actions of the permission cases stand, as covered counts them, in this order.
      NAMED_BY = { done: "of scenarios the system does", in_progress: "of scenarios in progress",
                   none: "of no scenario", draft: "of drafts only" }.freeze

      # What a walk found and did not read, by why, as the first row of covered says it: [one, many]; large stands
      # for the files over Tests::LARGEST.
      UNREAD = { large: ["file over %s", "files over %s"],
                 binary: ["file with a zero byte (binary, or UTF-16)", "files with a zero byte (binary, or UTF-16)"],
                 unreadable: ["file or directory that cannot be read", "files or directories that cannot be read"],
                 link: ["link not followed", "links not followed"],
                 project: ["other project", "other projects"] }.freeze

      def not_read(found) = UNREAD.keys.select { found.passed.key?(it) }

      # The first row of covered: how much was looked at and read, and what was found and not read, with its places;
      # with no file read, what it looked for, or why it looked for nothing. Rows.
      def files_read(found)
        return away_rows(found.away) if found.away

        passed = found.passed
        size   = "#{Tests::LARGEST / 1_000_000} MB"
        missed = not_read(found).map do |why|
          "#{count(passed[why].size, *UNREAD[why].map { it.sub("%s", size) })} at #{some(passed[why], 5)}"
        end
        looked = "Looked at #{count(found.looked, "file or directory", "files and directories")} under the current " \
                 "directory"
        where  = Vademecum.either(Tests::DIRECTORIES.map { "#{it}/" })
        text = [found.read.positive? ? "#{looked} and read #{count(found.read, "test file")}." :
                                       "Test files read: 0. #{looked} for files below #{where}, and for files named " \
                                       "#{Vademecum.either(Tests::FILES)}.",
                *("The spec is one file here, so the files next to it are not read as test files." if found.alone),
                *("Passed over: #{count(passed[:document].size, "document or report in a test directory",
                                        "documents or reports in test directories")}." if passed.key?(:document)),
                *("Not read: #{missed.join("; ")}." if missed.any?),
                *("To name scenarios yourself:" if found.read.zero?)].join(" ")
        [["", text], *(found.read.zero? ? command_rows("vademecum covered NAME…") : [])]
      end

      # Why no test file was read, where the spec stands, and what to do. Rows.
      def away_rows(away)
        apart = "No test file was read: the spec #{away.given} does not stand directly in the current directory, so " \
                "the tool does not know which project's tests are its."
        holder = "Run this from the directory that holds the spec's directory:"
        case away.why
        in :itself
          [["", "No test file was read: the spec is the current directory itself, so the tool does not know where " \
                "the project's tests are. #{holder}"], *command_rows("vademecum covered")]
        in :elsewhere then [["", "#{apart} Run this at the root of the project:"], *command_rows("vademecum covered")]
        in :below then [["", "#{apart} #{holder}"], *command_rows("vademecum covered")]
        in :within
          [["", "#{apart} Give the spec's directory as DIR (#{away.instead})" \
                "#{", or no DIR" if File.basename(away.instead) == Tests::SPEC}."]]
        end
      end

      # Commands as rows of their own, never one split across two.
      def command_rows(*all) = commands(all).map { ["", it] }

      # The scenarios by their marks, against the markers scenario :NAME that the test files carry; with no file read,
      # the names a test would carry. Rows: [lead, text].
      def scenarios_named(facts, read)
        all = facts.scenarios
        done, progress, drafts = %i[done in_progress draft].map { |mark| all.select { standing_of(it.line) == mark } }
        named  = ->(its) { its.select(&:named?) }
        where  = ->(it) { "named at #{places(it.markers)}" }
        left, going = [done, progress].map { |its| syms(its.select { it.usable && !it.named? }.map { it.line.name }) }
        does   = "Scenarios the system does (no status:): #{done.size}"
        rows = if read
                 [["", "#{does}; the test files read name #{named.(done).size}."],
                  *named.(done).map { ["  ", ":#{it.line.name} — #{where.(it)}"] },
                  *([["  ", "said to be done, and no test file that was read names it: #{left}"]] unless
                    left.empty?)]
               else
                 [["", "#{does}.#{" The end-to-end test of each would carry scenario :NAME: #{left}" unless
                                  left.empty?}"]]
               end
        if progress.any?
          told = read ? "; the test files read name #{named.(progress).size}." : (": #{going}." unless going.empty?)
          rows += [["", "Scenarios in progress (status: :in_progress): #{progress.size}#{told}"]]
          rows += named.(progress).map do
            ["  ", ":#{it.line.name} — #{where.(it)}. Is it finished? Then take status: off at #{it.line.at}. " \
                   "Questions along its way: #{along(it.line).questions.size}."]
          end
          rows += [["  ", "no test file that was read names it yet: #{going}"]] if read && !going.empty?
        end
        if named.(drafts).any?
          rows += [["", "Drafts (status: :draft): #{drafts.size}; the test files read name #{named.(drafts).size}."],
                   *named.(drafts).map do
                     ["  ", ":#{it.line.name} — a test file names a draft: the owner has not agreed to it; " \
                            "#{where.(it)}"]
                   end]
        end
        strange = facts.strangers.map do
          what = it.known ? ": :#{it.name} is #{where_said(it.name)}, not a scenario." :
                            ".#{" Did you mean :#{it.near}?" if it.near}"
          ["  ", "scenario :#{it.name} at #{places(it.markers)}#{what}"]
        end
        rows += [["", "On test files, and no scenario of the spec:"], *strange] if strange.any?
        aside = all.reject(&:usable).map { "#{Vademecum.literal(it.line.name)} (#{it.line.at})" }
        rows + (aside.empty? ? [] : [["", "Scenarios whose names cannot stand in scenario :NAME, so the tool cannot " \
                                          "look for them (only letters, digits and _ can): #{aside.join(", ")}"]])
      end

      # The permission cases by how far their actions stand, against the names that the test files carry; a case of an
      # action with a question near it is held, never "not named". Rows: [lead, text, indent].
      def cases_named(facts, read)
        sum   = ->(its) { "#{count(its.sum { it.cases.size }, "case")} of #{count(its.size, "action")}" }
        named = ->(its) { its.sum { it.named.size } }
        rows  = NAMED_BY.flat_map do |mark, label|
          its = facts.actions.select { it.standing == mark }
          hit = its.select { it.named.any? }
          next [] if its.empty? || (mark == :draft && hit.empty?)
          next [["  ", "#{label}: #{sum.(its)}; the test files read name #{named.(its)}, though the owner has not " \
                       "agreed to the drafts."], *action_rows(hit)] if mark == :draft

          stop, open = its.partition(&:held?)
          free  = (open - hit).select { it.cases.any? }
          asked = ". An open question holds #{sum.(stop)}: no test is expected until the owner answers" if stop.any?
          none  = "No test file that was read names a case of #{count(free.size, "action")} " \
                  "(#{count(free.sum { it.cases.size }, "case")}): #{syms(free.map(&:name))}. To list them:"
          [["  ", "#{label}: #{sum.(its)}#{"; the test files read name #{named.(its)}" if read}#{asked}."],
           *action_rows(hit),
           *([["    ", none, 8], *command_rows("vademecum cases #{free.one? ? free[0].name : "ACTION"}")] if
             read && free.any?)]
        end
        tail = read ? "; the test files read name #{named.(facts.actions)}." :
                      "; vademecum cases lists them, one test under each name."
        [["", "Permission cases: #{sum.(facts.actions)}#{tail}"], *rows, *strangers(facts.twisted)]
      end

      # One row for each action of which a test file names a case: how many of its cases, and the others; for an
      # action a question holds, or one of drafts only, where they are named instead (no test is expected for them).
      def action_rows(hit)
        width = hit.map { it.name.size + 1 }.max.to_i
        hit.map do |action|
          rest  = (action.cases - action.named).map(&:name)
          lead  = "    #{":#{action.name}".ljust(width)}  #{action.named.size}/#{action.cases.size}"
          where = "named at #{places(action.named.flat_map { action.markers[it.name] })}"
          next ["#{lead}  ", "held by a question; #{where}", 8] if action.held?
          next ["#{lead}  ", where, 8] if action.standing == :draft
          next [lead, "", 8] if rest.empty?

          ["#{lead}  ", "not named in them: #{rest.join(", ")}", 8]
        end
      end

      # The names of cases on test files that the spec does not have: each with the case of the other verdict when the
      # spec has it, or else the command that lists the cases of the action. Rows.
      def strangers(twisted)
        return [] if twisted.empty?

        lost = twisted.reject(&:twin).map(&:action).uniq
        [["  ", "on test files, and no case of the spec:"],
         *twisted.map { ["    ", "#{it.name} at #{places(it.markers)}#{": the spec says #{it.twin}" if it.twin}."] },
         *([["    ", "To list the cases of #{syms(lost)}:"]] if lost.any?),
         *command_rows(*lost.map { "vademecum cases #{it}" })]
      end

      # How many cases have no name the tool could look for. Rows: [lead, text].
      def nameless(facts)
        parts = [*("#{facts.readings} left to a reading" if facts.readings.positive?),
                 *("#{count(facts.unusable, "case")} under names that cannot be used" if facts.unusable.positive?)]
        parts.empty? ? [] : [["", "Cases without a name the tool can look for: #{together(parts)}. To list them:"],
                             *command_rows("vademecum cases")]
      end

      # Where a test file names it: the first three places, and how many more.
      def places(found) = some(found.map(&:at).uniq, 3)
      def some(all, shown) = together([*all.first(shown), *("#{all.size - shown} more" if all.size > shown)])
  end
end
