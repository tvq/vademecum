# frozen_string_literal: true

module Vademecum
  # Answers to vademecum. Three kinds: what the spec says; "not stated" (the name is there, nothing is said about
  # this); Unknown, raised when the name is not in the spec at all: whoever asked must not guess.
  class Book
    DOES = { creates: "creates", reads: "reads", changes: "changes", deletes: "deletes", on: "acts on" }.freeze
    WHO  = { creates: "Who creates it", reads: "Who reads it", changes: "Who changes it", deletes: "Who deletes it",
             on: "Other actions on it (on:)" }.freeze
    NOUN = { kind: "kind", state: "state", feature: "feature", value: "value of a feature", flag: "flag",
             info: "information", link: "link" }.freeze
    # What stands along the way of a scenario or a journey: what happens by itself to what the story touches, and
    # the rules, limits and questions about any of it.
    Along = Data.define(:events, :rules, :questions)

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
      row = ->(line, more = nil) { "    :#{line.name} — #{line.text}#{" (#{more})" if more}" }
      actors = lines(:actor).map { |actor| row.(actor, (roles(actor.name).any? ? "roles: #{syms(roles(actor.name))}" : nil)) }
      areas = lines(:area).map do |area|
        row.(area, "#{File.basename(area.file)}: actions #{count.(:action, area.name)}, " \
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
        line.word == :scenario ? story : ["#{i}. :#{part.name}#{tag}: #{part.text} (#{part.at})",
                                          *story.map { "   #{it}" }]
      end
      along(line) => { events:, rules:, questions: asked }
      product = lines(:product).first.name
      whole = lines(:question).count { Vademecum.list(it.opts[:about]).then { it.empty? || it.include?(product) } }
      areas = areas_of(line)
      [headline(line), "  areas: #{areas.empty? ? "the whole product" : syms(areas)}",
       "Story: as :#{line.args[1]} (#{intro(line.args[1])&.text}) I want #{line.text}.",
       line.word == :scenario ? "Steps:" : "Scenarios in order:", *steps,
       "Events along the way (#{events.size}):",
       *events.flat_map do |event|
         ["   :#{event.name}: #{event.text}; #{does(event)}", *effects(event).map { then_line(it, event) }]
       end,
       "Rules and limits along the way (#{rules.size}):", *rules.map { "    #{it}" },
       "Questions along the way (#{asked.size}):",
       *asked.flat_map { ["    #{it.text}   (#{it.at})", *answer_lines(it).map { |line| "      #{line}" }] },
       *("Questions about the whole product (#{whole}): vademecum about #{product}" if whole.positive?)].join("\n")
    end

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

    # The areas a scenario or a journey goes through: its own, those of its scenarios, those of the actions of its steps.
    # None: it is about the whole product.
    def areas_of(line) = [line, *parts_of(line), *doings_of(line)].filter_map(&:area).uniq

    # The effects that follow when a step is taken, in the order of effects: those of its action, without the ones said
    # for another kind or state than the step is taken for. None for a step outside the system.
    def follows(step)
      return [] unless step.args[1].is_a?(Symbol)

      doing = intro(step.args[1])
      effects(doing).reject { beside?(it.opts[:if], it.opts[:unless], step, doing) }
    end

    # Where things stand: how many questions are open, and which scenarios the system does not do yet. Every question
    # once, in the order in which they hold work up: along the way of a scenario in progress, along the way of a draft,
    # the others; each names the marked scenarios it stands along the way of, and has its answer recommended or assumed
    # under it, with why. Those with assumed: come first, apart: the code already does what each says. Each marked
    # scenario with the number of questions along its way, as its story counts them. Whether a scenario in progress is
    # finished, the tool cannot tell: it only reads the spec.
    def status
      progress, drafts, questions = marked(:in_progress), marked(:draft), lines(:question)
      gaps_line = "Gaps: #{gaps.size}. Details: vademecum gaps DIR."
      if [progress, drafts, questions].all?(&:empty?)
        return [waiting, "Nothing waits: no question is open, and the system does every scenario.", gaps_line]
               .join("\n")
      end

      ways = (progress + drafts).to_h { [it, along(it).questions] }
      held = (progress + drafts).flat_map { ways[it] }.uniq   # those of the scenarios in progress first
      tag = lambda do |question|
        on = { "in progress" => progress, "draft" => drafts }.filter_map do |kind, among|
          names = among.select { ways[it].include?(question) }.map(&:name)
          "#{kind} #{syms(names)}" if names.any?
        end
        "[#{on.join("; ")}] "
      end
      row = ->(line) { "  :#{line.name}, as :#{line.args[1]} — #{line.text}; questions along the way " \
                       "(#{ways[line].size})   (#{line.at})" }
      shown = lambda do |question|
        ["  #{tag.(question) if held.include?(question)}#{asked_line(question)}",
         *answer_lines(question).map { "      #{it}" }]
      end
      assumed, others = [*held, *(questions - held)].partition { it.opts.key?(:assumed) }
      out = [waiting]
      out += ["", "Assumed without the owner (#{assumed.size}): something is built on each. Confirm it, or say what " \
                  "holds instead.", *assumed.flat_map(&shown)] if assumed.any?
      out += ["", "Questions (#{others.size}):", *others.flat_map(&shown)] if others.any?
      out += ["", "Scenarios in progress (#{progress.size}): #{meaning(:in_progress)}", *progress.map(&row),
              "Whether one of them is finished, the tool cannot tell: the tracker or the owner can. " \
              "#{move(:in_progress, "its line")}"] if progress.any?
      out += ["", "Drafts (#{drafts.size}): #{meaning(:draft)}", *drafts.map(&row),
              move(:draft, "its line")] if drafts.any?
      [*out, "", gaps_line].join("\n")
    end

    def gaps_report
      out = ["Gaps: #{gaps.size}; a question about the same name stands next to #{gaps.count { asked(it).any? }} of them. " \
             "These are not errors: here the spec is silent. A statement in the spec closes a gap; whether the " \
             "question is about this very gap is for a person to judge."]
      GAPS.each do |kind, label|
        found = gaps.select { it.kind == kind }
        out << "" << "#{label} (#{found.size})#{found.empty? ? ": none" : ":"}"
        found.each do |gap|
          out << "  :#{gap.name} — #{gap.detail}   (#{gap.line.at})"
          out.concat(asked(gap).flat_map do |question|
            ["      question about this name: #{question.text}   (#{question.at})",
             *answer_lines(question).map { "        #{it}" }]
          end)
        end
      end
      out.join("\n")
    end

    def covered(*tested)
      all = names(:scenario)
      (tested - all).each { raise Vademecum.unknown(it, all, "a scenario") }
      done = all & tested
      areas = all.group_by { intro(it).area }
        .map { |area, its| "  #{area ? ":#{area}" : "without an area"}: #{(its & done).size}/#{its.size}" }
      trips = lines(:journey).map do |trip|
        missing = Vademecum.list(trip.opts[:through]) - done
        "  :#{trip.name}: #{missing.empty? ? "all covered" : "missing #{syms(missing)}"}"
      end
      share = all.empty? ? 0 : (100.0 * done.size / all.size).round
      ["Scenarios covered: #{done.size} of #{all.size} (#{share}%).", *areas, "Journeys:", *trips,
       *("Not covered: #{syms(all - done)}" if done != all)].join("\n")
    end

    # covered without names: the names that the test files carry (found, the values Tests.walk returns), set against
    # the scenarios and their marks, and against the permission cases and the questions that hold them. It says what it
    # knows, that a test file names something, and never that anything is tested or passes.
    def covered_by(found)
      perms = lines(:action).map { permission(it) }
      read  = found.read.positive?
      rows  = [*files_read(found),
               *([["", "A name on a file that was not read is not counted below."]] if not_read(found).any?),
               *scenarios_named(found.scenarios.group_by(&:name), read),
               *cases_named(perms, found.cases.group_by(&:name), read), *nameless(perms),
               ["", "The tool reads names: it does not run a test, and cannot tell whether a test under a name " \
                    "passes or tests what the name says."]]
      rows.flat_map { |lead, text, indent| fit(lead, text, indent || lead.size + 4) }.join("\n")
    end

    # Statements per word and per file.
    def stats
      columns = files.map { File.basename(it, ".rb") }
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
      def makers(thing) = creating(thing).map(&:name)
      def label(who)  = heirs(who).empty? ? ":#{who}" : ":#{who} (also #{syms(heirs(who))})"

      # The name, the word and the sentence, then (more) what the caller adds, then the rest of the header in words: who
      # sets a setting, how much a limit is, where a rule comes from, what the statement is about and why.
      def headline(line, *more)
        place = " in the area :#{line.area}" if line.area && line.word != :area
        about = Vademecum.list(line.opts[:about])
        [":#{line.name} — #{line.word}#{place} (#{line.at})", "  #{line.text}", *mark_line(line), *more,
         *("  #{set(line)}" if line.word == :setting), *("  amount: #{amount(line)}" if line.word == :limit),
         *("  source: #{source(line)}" if line.opts.key?(:source)), *("  about: #{syms(about)}" if about.any?),
         *("  because: #{line.opts[:because]}" if line.opts[:because])].join("\n")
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
      # where there are any.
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
        "#{question.text}   #{about.empty? ? "without about:" : "about #{about.join(", ")}"}   (#{question.at})"
      end

      # Under a question wherever one is printed with its text (status, scenario, gaps, cases; about quotes the whole
      # statement): its answer recommended or assumed, and why that answer. None for a question without either: there
      # because: is shown by about alone.
      def answer_lines(question)
        key = OPTIONS.fetch(:question).find { question.opts.key?(it) }
        return [] unless key

        ["#{key}: #{question.opts[key]}", *("because: #{question.opts[:because]}" if question.opts[:because])]
      end

      # Where a rule comes from: a sentence as it is written, anything else as the spec writes it.
      def source(rule)
        Vademecum.list(rule.opts[:source]).map { it.is_a?(String) ? it : Vademecum.literal(it) }.join(", ")
      end

      # How much a limit is, and per how long, in words: "3 requests per 15 minutes", "0.5 hours per 1 day".
      def amount(limit)
        per = Vademecum.list(limit.opts[:per])
        [quantity(*limit.args[2..]), *("per #{quantity(*per)}" if per.any?)].join(" ")
      end
      def quantity(count, unit)
        number = count.is_a?(Rational) ? (count.denominator == 1 ? count.numerator : count.to_f) : count   # 1r is 1
        "#{number} #{number == 1 ? unit.to_s.sub(/ies\z/, "y").chomp("s") : unit}"   # 1 day, 1 query, 2 days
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
        "#{"; because #{line.opts[:because]}" if line.opts[:because]}#{"; about #{syms(about)}" if about.any?}"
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
        later = lists.flat_map { listed(it) } - lists.map { initial(it) }
        shown = lists.map { life?(it) ? ":#{initial(it)}" : ":#{initial(it)} (feature :#{it.name})" }
        said = ->(condition) { condition.is_a?(Symbol) ? "if :#{entity.name} is :#{condition}" : condition_text(condition, entity) }
        other = inner(entity, :starts_as).reject { bare?(it) }.map do |line|
          found = [*Vademecum.list(line.opts[:if]).map(&said), *except(Vademecum.list(line.opts[:unless]).map(&said))]
          ":#{line.name} (#{found.join(", ")})"
        end
        made = creating(entity.name).flat_map do |maker|
          (given(maker) & later).map { ":#{it} (:#{maker.name} may create it so)" }
        end
        shown.empty? ? [] : ["Starts as: #{[*shown, *other, *made].join("; ")}"]
      end

      FIXED_SAID = { creator: "a word of the vocabulary, not a name of the spec: if: :creator means that whoever acts is " \
                              "the one who created this thing, that is, performed the action that creates it (creates:)",
                     own: "a word of the vocabulary, not a name of the spec: if: :own means that whoever acts is the one " \
                          "whose thing it is (of:), or is that thing itself" }.freeze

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
        parts = permit.ifs.map { condition_text(it, doing) } + except(permit.unlesses.map { condition_text(it, doing) })
        place = gate(doing) if permit.who.any?
        if place
          parts << (permit.also_outside ? "also if they do not belong to :#{place}" :
                                          "only if they belong to :#{place}: #{door_text(place)}")
        end
        parts.empty? ? "no conditions" : parts.join("; ")
      end

      def door_text(place)
        access = entry(place)
        access.opts[:through] ? "they have :#{access.opts[:through]}" : "they are #{Vademecum.either(access.args.map { ":#{it}" })}"
      end

      def condition_text(condition, doing)
        thing = thing_of(doing)
        case condition
        in String then "if #{condition}"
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
        in Hash then "if #{condition.map { |other, is| ":#{other} is #{either(is)}" }.join(" and ")}"   # one condition
        end
      end

      def short(line)
        return ":#{line.name} (event)" if line.word == :event
        return "effect of :#{(line.within || intro(line.name)).name}: “#{line.text}”" if line.word == :effect

        who = permits(line).map do |permit|
          [*permit.who.map { ":#{it}" }, *permit.ifs.map { Vademecum.literal(it) },
           *("unless #{Vademecum.literal(permit.line.opts[:unless])}" if permit.unlesses.any?)].join(" ")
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
        held = lines(:place, :define).select { it.opts.values_at(:in, :of).flatten.include?(name) }
        linked = lines(:one, :many).select { target(it) == name }.map { ":#{it.within.name} (#{it.word} :#{it.name})" }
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
          text = line.opts[name].is_a?(String) ? line.opts[name] : (line.text if line.name == name)
          [":#{name} — #{NOUN.fetch(local.sort)} in :#{local.owner} (#{line.at})",
           "  #{text || "not stated what it means: it has no sentence"}", "    #{line}"]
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
          note = "#{" — “#{step.text}”" if step.text}#{reasons(step)}"
          next ["#{i}. :#{who}, outside the system#{note}"] unless action.is_a?(Symbol)

          doing = intro(action)
          kind = step.opts[:if] && " (#{Vademecum.literal(step.opts[:if])})"
          ["#{i}. :#{who} :#{action}#{kind}: #{doing.text}; #{does(doing)}#{note}",
           *permits_for(doing, who).reject { beside?(it.ifs, it.unlesses, step, doing) }
             .map { "     when: #{conditions_and_reasons(it, doing)}" },
           *nevers(doing).reject { beside?(it.ifs, it.unlesses, step, doing) }
             .map { "     never: #{conditions_and_reasons(it, doing)}" },
           *follows(step).map { then_line(it, doing) }]
        end
      end

      def then_line(effect, doing) = "     then: #{outcome(effect, doing)}"

      # One effect in words: what follows, under which conditions, why and what it is about.
      def outcome(effect, doing) = "#{effect.text}#{when_text(effect, doing)}#{reasons(effect)}"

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

      def when_text(effect, doing)
        found = [*Vademecum.list(effect.opts[:if]).map { condition_text(it, doing) },
                 *except(Vademecum.list(effect.opts[:unless]).map { condition_text(it, doing) })]
        found.empty? ? "" : " (#{found.join(", ")})"
      end

      # The conditions under unless:, each put into words as after if:, as one exception: a list holds all at once,
      # so it reads "unless :order is :paid and the till is open". None: nothing.
      def except(conditions)
        conditions.empty? ? [] : ["unless #{conditions.map { it.delete_prefix("if ") }.join(" and ")}"]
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
          "#{count(passed[why].size, *UNREAD[why].map { format(it, size) })} at #{some(passed[why], 5)}"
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

      # The scenarios by their marks, against the markers scenario :NAME that the test files carry (at: by name); with
      # no file read, the names a test would carry. Rows: [lead, text].
      def scenarios_named(at, read)
        all    = lines(:scenario)
        usable = all.select { it.name.to_s.match?(Case::SPELLED) }
        done, progress, drafts = [nil, :in_progress, :draft].map { |mark| all.select { it.opts[:status] == mark } }
        named  = ->(its) { its.select { at.key?(it.name) } }
        where  = ->(line) { "named at #{places(at[line.name])}" }
        left, going = [done, progress].map { |its| syms((its & usable).map(&:name) - at.keys) }
        does   = "Scenarios the system does (no status:): #{done.size}"
        rows = if read
                 [["", "#{does}; the test files read name #{named.(done).size}."],
                  *named.(done).map { ["  ", ":#{it.name} — #{where.(it)}"] },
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
            ["  ", ":#{it.name} — #{where.(it)}. Is it finished? Then take status: off at #{it.at}. Questions along " \
                   "its way: #{along(it).questions.size}."]
          end
          rows += [["  ", "no test file that was read names it yet: #{going}"]] if read && !going.empty?
        end
        if named.(drafts).any?
          rows += [["", "Drafts (status: :draft): #{drafts.size}; the test files read name #{named.(drafts).size}."],
                   *named.(drafts).map do
                     ["  ", ":#{it.name} — a test file names a draft: the owner has not agreed to it; #{where.(it)}"]
                   end]
        end
        strange = at.except(*usable.map(&:name)).map do |name, found|
          what = known?(name) ? ": :#{name} is #{where_said(name)}, not a scenario." :
                                ".#{Vademecum.hint(name, all.map(&:name))}"
          ["  ", "scenario :#{name} at #{places(found)}#{what}"]
        end
        rows += [["", "On test files, and no scenario of the spec:"], *strange] if strange.any?
        aside = (all - usable).map { "#{Vademecum.literal(it.name)} (#{it.at})" }
        rows + (aside.empty? ? [] : [["", "Scenarios whose names cannot stand in scenario :NAME, so the tool cannot " \
                                          "look for them (only letters, digits and _ can): #{aside.join(", ")}"]])
      end

      # The permission cases by how far their actions stand, against the names that the test files carry (at: by
      # name); a case of an action with a question near it is held, never "not named". Rows: [lead, text, indent].
      def cases_named(perms, at, read)
        sum   = ->(its) { "#{count(its.sum { it.cases.size }, "case")} of #{count(its.size, "action")}" }
        named = ->(its) { its.sum { |perm| perm.cases.count { at.key?(it.name) } } }
        held  = perms.select { asked_near(it.doing).any? }
        rows  = NAMED_BY.flat_map do |mark, label|
          its = perms.select { standing(it.doing.name) == mark }
          hit = its.select { |perm| perm.cases.any? { at.key?(it.name) } }
          next [] if its.empty? || (mark == :draft && hit.empty?)
          next [["  ", "#{label}: #{sum.(its)}; the test files read name #{named.(its)}, though the owner has not " \
                       "agreed to the drafts."], *action_rows(hit, held, at)] if mark == :draft

          stop, free = its & held, (its - held - hit).select { it.cases.any? }
          asked = ". An open question holds #{sum.(stop)}: no test is expected until the owner answers" if stop.any?
          none  = "No test file that was read names a case of #{count(free.size, "action")} " \
                  "(#{count(free.sum { it.cases.size }, "case")}): #{syms(free.map { it.doing.name })}. To list them:"
          [["  ", "#{label}: #{sum.(its)}#{"; the test files read name #{named.(its)}" if read}#{asked}."],
           *action_rows(hit, held, at),
           *([["    ", none, 8], *command_rows("vademecum cases #{free.one? ? free[0].doing.name : "ACTION"}")] if
             read && free.any?)]
        end
        tail = read ? "; the test files read name #{named.(perms)}." :
                      "; vademecum cases lists them, one test under each name."
        [["", "Permission cases: #{sum.(perms)}#{tail}"], *rows, *strangers(perms, at)]
      end

      # One row for each action of which a test file names a case: how many of its cases, and the others; for an
      # action a question holds, or one of drafts only, where they are named instead (no test is expected for them).
      def action_rows(hit, held, at)
        width = hit.map { it.doing.name.size + 1 }.max.to_i
        hit.map do |perm|
          named = perm.cases.map(&:name).select { at.key?(it) }
          rest  = perm.cases.map(&:name) - named
          lead  = "    #{":#{perm.doing.name}".ljust(width)}  #{named.size}/#{perm.cases.size}"
          where = "named at #{places(named.flat_map { at[it] })}"
          next ["#{lead}  ", "held by a question; #{where}", 8] if held.include?(perm)
          next ["#{lead}  ", where, 8] if standing(perm.doing.name) == :draft
          next [lead, "", 8] if rest.empty?

          ["#{lead}  ", "not named in them: #{rest.join(", ")}", 8]
        end
      end

      # The name of a case on a test file that the spec does not have, when its first part is an action and its second
      # an actor or a role of the spec (anything else is not a case's name, and nothing is said): with the case of the
      # other verdict when the spec has it, or else the command that lists the cases of the action. Rows.
      def strangers(perms, at)
        known = perms.flat_map { |perm| perm.cases.map(&:name) }
        doers, whos = names(:action).map(&:to_s), names(:actor, :role).map(&:to_s)
        odd = at.except(*known).filter_map do |name, found|
          action, who, *, verdict = parts = name.split(Case::JOIN)
          next unless doers.include?(action) && whos.include?(who)

          twin = [*parts[...-1], (Case::VERDICTS.values - [verdict]).first].join(Case::JOIN)
          [name, places(found), (twin if known.include?(twin)), action]
        end
        lost = odd.reject { it[2] }.map(&:last).uniq
        return [] if odd.empty?

        [["  ", "on test files, and no case of the spec:"],
         *odd.map { |name, where, twin, _| ["    ", "#{name} at #{where}#{": the spec says #{twin}" if twin}."] },
         *([["    ", "To list the cases of #{syms(lost)}:"]] if lost.any?),
         *command_rows(*lost.map { "vademecum cases #{it}" })]
      end

      # How many cases have no name the tool could look for. Rows: [lead, text].
      def nameless(perms)
        readings, aside = perms.sum { it.readings.size }, perms.sum { (it.unspelled + it.clashed).size }
        parts = [*("#{readings} left to a reading" if readings.positive?),
                 *("#{count(aside, "case")} under names that cannot be used" if aside.positive?)]
        parts.empty? ? [] : [["", "Cases without a name the tool can look for: #{together(parts)}. To list them:"],
                             *command_rows("vademecum cases")]
      end

      # Where a test file names it: the first three places, and how many more.
      def places(found) = some(found.map(&:at).uniq, 3)
      def some(all, shown) = together([*all.first(shown), *("#{all.size - shown} more" if all.size > shown)])
  end
end
