# frozen_string_literal: true

require "rbconfig"

# Loads a spec written in the words of docs/words.md. A spec file is Ruby made of bare words: Kernel#load runs
# it wrapped in Vocabulary, so no word needs a receiver. Every word is a plain method that records one immutable
# Statement with its file and lines: nothing is evaluated from a string, there is no method_missing and no method is
# made up at run time. Before any file runs, every file is parsed: only words may stand at its top level. Where a
# word stands is checked as it is said; what it points at, once every file is in.
module Vademecum
  VERSION = "0.0.7"   # vademecum --version prints it; .claude-plugin/plugin.json carries the same, and a test checks it

  # What the tool says itself. It may quote what a spec or a person wrote, and shows it so that it cannot act on the
  # terminal (harmless).
  Said        = Class.new(StandardError) do
    def initialize(message = nil) = super(message && Vademecum.harmless(message))
  end
  Error       = Class.new(Said)
  Unknown     = Class.new(Error)           # a name the spec does not know: whoever asked must not guess
  Unavailable = Class.new(StandardError)   # this Ruby lacks what vademecum needs: no mistake in the spec
  Misuse      = Class.new(Said)              # a known name that a command does not take: wrong usage, not the spec's

  WORDS   = %i[product area actor role external place accessed_by define one many kinds states starts_as flag action
               allow never effect event scenario step journey rule formula example limit setting question].freeze
  CRUD    = %i[creates reads changes deletes on].freeze
  NAMING  = %i[product area actor role external place define action event scenario journey rule limit setting].freeze
  ENTITY  = %i[actor place define].freeze
  BEING   = %i[one many states starts_as flag].freeze
  TOP     = %i[product area actor external place define action event effect scenario journey rule limit setting
               question].freeze
  INSIDE  = { actor: [:role, *BEING], place: [:accessed_by, :kinds, *BEING], define: [:kinds, *BEING],
              action: %i[allow never effect], event: %i[effect], scenario: %i[step], rule: %i[formula example] }.freeze
  REASONS = %i[because about].freeze   # the options that go with every word
  # What each word takes besides them.
  OPTIONS = { role: %i[is], place: %i[in], define: %i[in of], accessed_by: %i[through], one: %i[is optional],
              many: %i[is], starts_as: %i[if unless], action: CRUD + %i[from to by if unless also_outside via],
              event: CRUD + %i[from to via], allow: %i[if unless also_outside], never: %i[if unless],
              effect: %i[creates changes deletes to sets clears via if unless only], scenario: %i[status],
              step: %i[if], journey: %i[through], rule: %i[source], limit: %i[per], setting: %i[by default],
              question: %i[recommended assumed] }.freeze
  # The marks of a scenario that the system does not do (yet). A scenario without status: is done: the system does it.
  MARKS   = { draft: "not agreed with the owner yet; the system does not do it",
              in_progress: "agreed, the owner said to build it; the system does not do it yet" }.freeze
  FREE    = %i[kinds states example].freeze   # their other keywords are values or inputs, not options
  LOOSE   = { setting: %i[default], rule: %i[source] }.freeze   # options whose value may be of any kind of PLAIN
  # Options that take no list of names, so a list is the mistake there, whatever it holds; through: of a journey does,
  # but the scenarios stand in order in it, and one may stand there twice.
  SINGLE  = [*CRUD, :in, :is, :optional, :via, :through, :also_outside, :status, :per].freeze
  PLAIN   = [NilClass, TrueClass, FalseClass, Symbol, String, Integer, Float, Rational, Array, Hash].freeze
  BREAK   = /[[:space:]]*\R[[:space:]]*/   # a line break in a name or a sentence, and the space around it
  # The characters that embed, override or isolate a direction of writing: what follows one stands in another order
  # than it was written ("pay", U+202E and "now" as "paywon"). The marks that a text written from right to left needs
  # (U+200E, U+200F, U+061C) are none of them.
  TURNS   = "\u202a-\u202e\u2066-\u2069"
  # The control characters: a line feed and a carriage return, which end a line of an answer on the page, are none.
  CONTROL = /[[:cntrl:]&&[^\n\r]]/
  UNSEEN  = /\p{Default_Ignorable_Code_Point}/   # what shows as nothing: a zero-width space or joiner, a soft hyphen
  HIDDEN  = /[#{TURNS}]|#{CONTROL}|#{UNSEEN}/   # each character that is not shown: a name holds none
  # What ends the tool wherever it comes, and is no mistake in a line of the spec: a signal, by which whoever runs the
  # tool stops it, and memory that has run out.
  ENDING  = [SignalException, NoMemoryError].freeze
  FIXED   = %i[creator own].freeze            # condition words that are not names of the spec
  GEMS    = %i[gem gem_original_require].freeze   # what RubyGems adds to Ruby's own, where it is loaded
  # The libraries of Ruby's own that the tool uses, Prism apart; digest/sha2 is loaded by digest, when it is needed.
  OWN     = %w[rbconfig digest digest/sha2 find did_you_mean json].freeze
  MAIN    = "main.rb"                         # in a spec of several files: the one that describes the product
  TIME    = %i[seconds minutes hours days].freeze
  UNITS   = (TIME + %i[characters kilobytes attempts requests queries]).freeze

  # file is its absolute path, and below the same below the directory of the spec: two files may share a base name, so
  # that is what every answer and error shows. line and last_line: where its source text starts and ends in the file,
  # its block included.
  Statement = Data.define(:word, :args, :opts, :within, :area, :file, :below, :line, :last_line) do
    def name = args.first.is_a?(Symbol) ? args.first : nil
    def text = args.find { it.is_a?(String) }
    def at   = "#{below}:#{line}"
    def to_s = "#{source}   (#{at})"

    # The lines it takes, quoted from the file, read as UTF-8 as Ruby reads the file itself, whatever the locale says.
    def code = File.readlines(file, encoding: Encoding::UTF_8)[(line - 1)..(last_line - 1)].join

    # The sentences of the values that kinds and states list, by the name of the value; none for another word.
    def sentences = %i[kinds states].include?(word) ? opts.except(*REASONS) : {}

    # The statement as it reads in the spec. A formula is code, so it is its first line as it is written.
    def source
      return code.lines.first.strip if word == :formula

      plain = args - sentences.keys
      "#{word} #{[*plain.map { Vademecum.literal(it) }, *opts.map { "#{_1}: #{Vademecum.literal(_2)}" }].join(", ")}"
    end
  end

  # The 28 words. Each records one statement; whether it makes sense is checked once every file is in.
  # Every word hands its block on: say refuses a block after a word that opens none, instead of dropping it.
  module Vocabulary
    LEFT = Object.new.freeze   # no sentence was given; nil would be one that is no sentence

    def product(name, text, **, &)             = Vademecum.say(:product, [name, text], **, &)
    def area(name, text, **, &)                = Vademecum.say(:area, [name, text], **, &)
    def actor(name, text, **, &)               = Vademecum.say(:actor, [name, text], **, &)
    def role(name, text, **, &)                = Vademecum.say(:role, [name, text], **, &)
    def external(name, text, **, &)            = Vademecum.say(:external, [name, text], **, &)
    def place(name, text, **, &)               = Vademecum.say(:place, [name, text], **, &)
    def accessed_by(*who, **, &)               = Vademecum.say(:accessed_by, who, **, &)
    def define(name, text, **, &)              = Vademecum.say(:define, [name, text], **, &)
    def one(name, text = LEFT, **, &)          = Vademecum.say(:one, LEFT.equal?(text) ? [name] : [name, text], **, &)
    def many(name, text = LEFT, **, &)         = Vademecum.say(:many, LEFT.equal?(text) ? [name] : [name, text], **, &)
    def kinds(*names, **defined, &)            = Vademecum.say(:kinds, names + (defined.keys - REASONS), **defined, &)
    def states(*names, **defined, &)           = Vademecum.say(:states, names + (defined.keys - REASONS), **defined, &)
    def starts_as(value, **, &)                = Vademecum.say(:starts_as, [value], **, &)
    def flag(name, text, **, &)                = Vademecum.say(:flag, [name, text], **, &)
    def action(name, text, **, &)              = Vademecum.say(:action, [name, text], **, &)
    def allow(*who, **, &)                     = Vademecum.say(:allow, who, **, &)
    def never(**, &)                           = Vademecum.say(:never, [], **, &)
    def effect(*args, **, &)                   = Vademecum.say(:effect, args, **, &)
    def event(name, text, **, &)               = Vademecum.say(:event, [name, text], **, &)
    def scenario(name, hero, text, **, &)      = Vademecum.say(:scenario, [name, hero, text], **, &)
    def step(*args, **, &)                     = Vademecum.say(:step, args, **, &)
    def journey(name, hero, text, **, &)       = Vademecum.say(:journey, [name, hero, text], **, &)
    def rule(name, text, **, &)                = Vademecum.say(:rule, [name, text], **, &)
    def formula(rule, &)                       = Vademecum.say(:formula, [rule], &)
    def example(**, &)                         = Vademecum.say(:example, [], **, &)
    def limit(name, text, amount, unit, **, &) = Vademecum.say(:limit, [name, text, amount, unit], **, &)
    def setting(name, text, **, &)             = Vademecum.say(:setting, [name, text], **, &)
    def question(text, **, &)                  = Vademecum.say(:question, [text], **, &)
  end

  class << self
    # Loads one spec, a file or every .rb file under a directory in name order, and checks the whole. Returns a Book.
    # A directory whose name ends in .rb is no spec file and is skipped; the files in it are not.
    def load(path)
      path  = File.expand_path(path)
      root  = File.directory?(path) ? path : File.dirname(path)
      files = if root == path
                Dir.glob("**/*.rb", base: path).map { File.join(path, it) }.reject { File.directory?(it) }
                   .sort_by { [it == File.join(path, MAIN) ? 0 : 1, it] }
              else [path].select { File.file?(it) }
              end
      raise Error, "#{path}: there are no spec files here" if files.empty?

      @below = files.to_h { [it, below(it, root)] }
      # All of them before the first one runs.
      @ends = files.to_h { [it, ends(examine(it, @below.fetch(it)))] }
      @said, @open = [], []
      files.each { read(it) }
      Book.new(@said.freeze, @below.freeze).check!
    ensure
      @said = @open = @file = @area = @ends = @below = nil
    end

    def say(word, args, **opts, &block)
      raise Error, "the words of a spec work only inside Vademecum.load" unless @said

      place = caller_locations.find { it.path == @file }
      line = place&.lineno
      here = "#{@below.fetch(@file)}:#{line}"
      stands!(word, here)
      plain!(word, args, opts, here)
      args, opts = one_line(args), one_line(opts, free(word, opts))
      placed!(word, args, opts, here)
      raise Error, "#{here}: #{word} does not open a block (do … end); these do: #{INSIDE.keys.join(", ")}" if
        block && !INSIDE.key?(word)

      @area, @first = (word == :area ? args.first : @area), false
      statement = Statement.new(word:, args: args.freeze, opts: opts.freeze, within: @open.last, area: @area,
                                file: @file, below: @below.fetch(@file), line:, last_line: last_line(word, place))
      @said << (statement = word == :formula ? statement : Ractor.make_shareable(statement))   # a formula is code
      return statement unless block

      @open.push(statement)
      block.call
      @open.pop
      statement
    end

    # nil, or a list or { … } with nothing in it.
    def nothing?(value) = NilClass === value || ((Array === value || Hash === value) && value.empty?)

    def list(value)  = value.nil? ? [] : (value.is_a?(Array) ? value : [value])

    # What stands in a value that is no list and no hash, however deep, in order. One that holds itself is entered once.
    def atoms(value)
      left, entered, found = [value], {}.compare_by_identity, []
      until left.empty?
        given = left.shift
        if !((Array === given || Hash === given) && plain?(given)) then found << given
        elsif !entered.key?(given) then (entered[given] = true) && left.unshift(*given.to_a)
        end
      end
      found
    end

    # Is it of the kinds that a statement is made of and data has a form for (Plain.value), and nothing more: no object
    # of a class made from one of them, nor one with methods of its own, which could do anything when it is compared?
    def plain?(value, kinds = PLAIN)
      kinds.include?(Kernel.instance_method(:class).bind_call(value)) &&
        Kernel.instance_method(:singleton_methods).bind_call(value).empty?
    end

    # Is it a range between two numbers, names or sentences, or with one of its ends open? One may be a free value.
    def range?(value)
      return false unless plain?(value, [Range])

      ends = [value.begin, value.end].compact
      ends.any? && ends.none? { Array === it || Hash === it }
    end

    # The same as atoms, with the ends of a range in place of the range.
    def bounds(value) = atoms(value).flat_map { range?(it) ? [it.begin, it.end].compact : [it] }

    def either(them) = [*them[..-3], them.last(2).join(" or ")].join(", ")   # "a, b or c"

    # A quoted sentence that says something: not an empty one, nor one of spaces or of characters that are not shown.
    def sentence?(value) = String === value && seen?(value)

    # Does a text hold a character that is seen where it is shown (legible)?
    def seen?(text) = legible(text).gsub(UNSEEN, "").match?(/[^[:space:]]/)

    # A name, or what holds names (a list, a hash; free: keys whose values stay as written), with each line break
    # in a name, and the space around it, read as one space: a name stands on one line wherever it is shown.
    def one_line(value, free = [])
      case value
      when Symbol then value.name.match?(BREAK) ? value.name.gsub(BREAK, " ").to_sym : value
      when Array  then value.map { one_line(it) }
      when Hash   then value.to_h { |key, held| [one_line(key), free.include?(key) ? held : one_line(held)] }
      else value
      end
    end

    # Text as it is shown, in an answer, a drawing, a sketch, the document and the page: in the order it was written,
    # without the characters that set what follows them in another (TURNS), and each control character but a line break
    # a space. Nothing that looks for something in a text may come before this.
    def legible(text) = text.to_s.delete(TURNS).gsub(CONTROL, " ")

    # Text of an error, which quotes what was written: each of those characters, and a carriage return, as Ruby writes
    # it (\u202E, \e), so that the reader finds it in the spec.
    def harmless(text) = Plain.text(text.to_s).gsub(/[#{TURNS}]|#{CONTROL}|\r/o) { it.dump[1...-1] }

    # A likely meant name: a near spelling, or else a longer name it starts (:admin, :administrator). The spelling
    # checker is required here, where it is used: without RubyGems Ruby does not load it at the start. A Ruby that
    # cannot load it gives no hint, and nothing else changes.
    def hint(word, among) = near(word, among)&.then { " Did you mean :#{it}?" } || ""
    def near(word, among)
      require "did_you_mean"
      words, word = among.map(&:to_s).uniq, word.to_s
      DidYouMean::SpellChecker.new(dictionary: words).correct(word).first ||
        (words.find { it.start_with?(word) } if word.size >= 3)
    rescue LoadError, ArgumentError, EncodingError   # the last two: a text that is not valid is near to no name
      nil
    end

    # The option of a kinds, states or example line that a key there misspells, or nil: because with one letter missing,
    # extra, different or swapped with its neighbour; about only with two neighbours swapped, as abort or bout may be a
    # value.
    def slip(key)
      word    = key.to_s
      cut     = ->(text) { text.size.times.map { |at| text[0...at] + text[at + 1..] } }
      swapped = ->(text) { (text.size - 1).times.map { |at| text[0...at] + text[at, 2].reverse + text[at + 2..] } }
      changed = ->(text) { word.size == text.size && word.chars.zip(text.chars).one? { _1 != _2 } }
      return :because if cut.("because").include?(word) || cut.(word).include?("because") || changed.("because") ||
        swapped.("because").include?(word)

      :about if swapped.("about").include?(word)
    end

    def unknown(value, among, what)
      shown = sentence?(value.to_s) ? ":#{one_line(value)}" : literal(value)
      Unknown.new("#{shown} is not #{what}.#{hint(value, among)}\n" \
                  "The spec does not know it. Do not guess and do not add it yourself: ask the owner of the spec.")
    end

    # What Ruby raised, on one line: its class and the first line of its message, where it has one and does not refuse;
    # and what it says alone, or its class.
    def raised(error) = [kind_of(error), said_by(error)].uniq.reject(&:empty?).join(": ")
    def told(error)   = said_by(error).then { it.empty? ? kind_of(error) : it }

    # An exact number as it is, never rounded: a finite decimal as one ("0.23"), any other fraction as it is ("1/3").
    def exact(number)
      twos, fives = [2, 5].map { |prime| number.denominator.digits(prime).index(&:nonzero?) }   # how often it is in it
      places = [twos, fives].max
      return "#{number.numerator}/#{number.denominator}" unless number.denominator == (2**twos) * (5**fives)
      return number.numerator.to_s if places.zero?

      digits = (number.abs * (10**places)).to_i.to_s.rjust(places + 1, "0")
      "#{"-" if number.negative?}#{digits.insert(-places - 1, ".")}"
    end

    # A value as it reads in a spec. around are the lists and hashes it stands in: one that stands in itself, or too
    # deep, is cut.
    def literal(value, around = [])
      return [value.begin, value.end].map { literal(it) unless it.nil? }.join(value.exclude_end? ? "..." : "..") if
        range?(value)
      return Plain.shown(value) { Plain.faceless?(value) ? Plain.kind(value) : value.inspect } unless
        plain?(value) || Proc === value

      case value
      when Rational then "#{exact(value)}r"
      when Proc     then "->(…) { … }"
      when Array, Hash   # per: [1r, :days], not [(1/1), :days]
        list = Array === value
        return list ? "[...]" : "{...}" if around.size == Plain::DEPTH || around.any? { it.equal?(value) }
        within = [*around, value]
        return "[#{value.map { literal(it, within) }.join(", ")}]" if list

        "{#{value.map { |key, held| "#{literal_key(key, within)}#{literal(held, within)}" }.join(", ")}}"
      else value.inspect
      end
    end

    # The key of a hash with what stands after it: "net: ", "\"a b\": " or "\"of\" => ".
    def literal_key(key, around)
      Symbol === key ? { key => 0 }.inspect.delete_prefix("{").delete_suffix("0}") : "#{literal(key, around)} => "
    end

    # Memory that has run out may come from Ruby without a backtrace: then it is given the one line that is known, of
    # the spec that was running. Any other error stays as it is, and so does a frozen one, which takes none.
    def placed(error, file, line)
      error.set_backtrace([[file, *line].join(":")]) if
        NoMemoryError === error && !error.frozen? && error.backtrace.to_a.empty?
    end

    # The place in the spec at path that an error came from, as every error of a spec says it ("main.rb:3", or the file
    # alone where the line is not known), or nil when no Ruby of the spec was running.
    def origin(error, path)
      path = File.expand_path(path)
      root = File.directory?(path) ? path : File.dirname(path)
      error.backtrace.to_a.each do |at|
        file, line = at.b.match(/\A(.+?)(?::(\d+)(?::in .*)?)?\z/mn)&.captures
        next unless file   # a line that names none

        ours = root == path ? file.start_with?(File.join(root, "").b) && file.end_with?(".rb") : file == path.b
        return [below(file, root), *line].join(":") if ours
      end
      nil
    end

    private
      def kind_of(error) = error.class.to_s.gsub(Plain::ADDRESS, "")
      def said_by(error)
        Plain.text(error.message.to_s).lines.first.to_s.strip
      rescue *ENDING
        raise
      rescue Exception   # an error of the spec's own may refuse to say anything
        ""
      end

      # The path of a file below the directory of the spec, as UTF-8 whatever the locale says.
      def below(file, root) = file.b.delete_prefix(File.join(root, "").b).force_encoding(Encoding::UTF_8).scrub.freeze

      # A spec file is a list of statements, each a word said at the top level. Given the wrong directory, the tool
      # must not run the Ruby it finds there, so a file that is anything else stops loading before any file runs.
      # This is no sandbox: the arguments and blocks of a statement are Ruby too, and they run when the file does.
      # shown is the file's path below the directory given: two files may share a base name. A file without a single
      # word at its top level, and without a near miss of one, is no spec file with mistakes in it but some other Ruby
      # file, most likely in a directory that is not a spec, so it is named as such and not taken for misspelt words.
      # A near miss keeps it a spec file: told to take it out, a reader would delete a fact for a typing mistake. The
      # hints hold both for a stray line or file in a real spec and for a directory that is not a spec at all.
      # Returns the parsed file.
      def examine(file, shown)
        result = parse(file, shown)
        text = result.source.source.dup.force_encoding(Encoding::UTF_8)
        unless text.valid_encoding?
          line = text.lines.index { !it.valid_encoding? } + 1
          raise Error, "#{shown}:#{line}: this file is not text in UTF-8; write it again in UTF-8"
        end
        if (error = result.errors.min_by { it.location.start_offset })
          raise Error, "#{shown}:#{error.location.start_line}: this is not valid Ruby (#{error.message})"
        end

        body = result.value.statements.body
        if body.any? && body.none? { word?(it) }
          miss = body.find { near_miss?(it) }
          raise Error, "#{shown}:#{miss.location.start_line}: #{no_word(miss.name)}" if miss
          raise Error, "#{shown}:#{body.first.location.start_line}: this is not a spec file: none of its statements " \
                       "starts with a word of the vocabulary, and no file was run. #{stray("take this file out")}"
        end

        body.each do |node|
          here = "#{shown}:#{node.location.start_line}"
          case node
          in _ if word?(node) then next
          in Prism::CallNode[receiver: nil, name:] unless ruby?(name)
            raise Error, "#{here}: #{no_word(name)}"   # not Ruby's own: most likely a misspelt word
          else
            raise Error, "#{here}: this is #{code(node)}, not a statement of a spec, and no file was run. " \
                         "#{stray("remove this line")}"
          end
        end
        doubled!(result, shown)
        result.value
      end

      # Of two keys of one name Ruby keeps the last and drops the other: an if: would be lost, or the sentence of
      # a state.
      def doubled!(result, shown)
        found = result.warnings.select { it.type == :duplicated_hash_key }.min_by { it.location.start_offset } or return

        raise Error, "#{shown}:#{found.location.start_line}: #{found.location.slice} stands twice in one statement " \
                     "or list; only the last would count. Write each key once"
      end

      # Where the statements of a parsed file end: the last line of each call of a word, by the word and the line it
      # starts on, and there by the id Prism gave the call. Only numbers are kept, not the tree. A heredoc stands below
      # the call it belongs to, so its closing line counts too. The tree is walked without recursion: a long chain of
      # + in a sentence is a deep one. It is walked once down and once up: up, each node hands the closing line of the
      # lowest heredoc in it to the one it stands in.
      def ends(tree)
        nodes, outer, lowest = [tree], {}.compare_by_identity, {}.compare_by_identity
        nodes.each { |node| node.compact_child_nodes.each { outer[it] = node }.then { nodes.concat(it) } }
        nodes.reverse_each do |node|
          closed = node.closing_loc.start_line if node.respond_to?(:heredoc?) && node.heredoc?
          line   = [closed, lowest[node]].compact.max or next
          lowest[node] = line
          lowest[outer[node]] = [line, lowest[outer[node]]].compact.max
        end
        nodes.select { word?(it) }.each_with_object({}) do |node, found|
          span = node.location
          (found[[node.name, span.start_line]] ||= {})[node.node_id] = [span.end_line, lowest[node]].compact.max
        end
      end

      # The last line of the statement said at a place in the file that runs. Ruby compiles a file from the tree Prism
      # gives, so the place knows the id of its call, which tells two calls of one word on one line apart. A Ruby that
      # does not tell the id gives the first of them, and a word that is not found on its line ends where it starts.
      def last_line(word, place)
        ends = @ends.dig(@file, [word, place&.lineno]) or return place&.lineno
        ends[node_id(place)] || ends.values.first
      end

      def node_id(place)
        RubyVM::AbstractSyntaxTree.node_id_for_backtrace_location(place) if defined?(RubyVM::AbstractSyntaxTree)
      end

      def word?(node) = node.is_a?(Prism::CallNode) && node.receiver.nil? && Vocabulary.method_defined?(node.name)

      # A method of Ruby's own at the top level of a file, with or without RubyGems: Ruby code, not a misspelt word.
      def ruby?(name) = TOPLEVEL_BINDING.receiver.respond_to?(name, true) || GEMS.include?(name)

      # Not a word and not Ruby's own, but near enough to a word that the message for it would say "Did you mean …?".
      def near_miss?(node)
        node.is_a?(Prism::CallNode) && node.receiver.nil? && !ruby?(node.name) &&
          !hint(node.name, Vocabulary.instance_methods).empty?
      end
      def stray(remedy) = "Every .rb file under the directory given must be a spec file: #{remedy}, or give the " \
                          "directory of the spec (usually vademecum/)"

      # Prism comes with Ruby 3.4 and newer. A Ruby that cannot load it, or a file that cannot be read, gets one line.
      def parse(file, shown)
        load_prism
        Prism.parse_file(file)
      rescue LoadError => error
        raise Unavailable, "vademecum cannot run here: Ruby #{RUBY_VERSION} at #{RbConfig.ruby} cannot load Prism, " \
                           "with which it reads spec files (#{error.message}). This is not a mistake in the spec: " \
                           "run vademecum on a standard Ruby 3.4 or newer, which comes with Prism."
      rescue SystemCallError => error   # its message ends in the absolute path; the bare description is enough
        raise Error, "#{shown}: this file cannot be read (#{SystemCallError.new(nil, error.errno).message}); fix it, " \
                     "or take it out of the directory of the spec"
      end

      # In Ruby 3.4 and 4.0 Prism loads without RubyGems, which bin/vademecum leaves out for a faster start. In 4.1 it
      # is a gem that comes with Ruby, and only RubyGems finds it. From then on every require goes through RubyGems,
      # which prefers a newer gem installed here to what comes with Ruby, so all else the tool uses is loaded before it.
      def load_prism
        require "prism"
      rescue LoadError
        OWN.each { load_own(it) }
        require "rubygems"
        require "prism"
      end

      # One that this Ruby lacks is missed where it is used, as in a Ruby that loads Prism without RubyGems.
      def load_own(library)
        require library
      rescue LoadError
        nil
      end

      # What stands at the top level of a file instead of a statement, in a few words.
      def code(node)
        case node
        in Prism::CallNode[receiver: nil, name:]                then "Ruby's #{name}"
        in Prism::CallNode[receiver:]                           then "a call on #{receiver.slice.lines.first.strip}"
        in Prism::ClassNode | Prism::SingletonClassNode         then "a class"
        in Prism::ModuleNode                                    then "a module"
        in Prism::DefNode                                       then "a method definition"
        in Prism::IfNode | Prism::UnlessNode | Prism::CaseNode  then "a condition"
        in Prism::CaseMatchNode                                 then "a condition"
        in Prism::WhileNode | Prism::UntilNode | Prism::ForNode then "a loop"
        else node.type.end_with?("_write_node") ? "an assignment" : "Ruby code"
        end
      end

      def no_word(name) = "there is no word #{name}.#{hint(name, Vocabulary.instance_methods).delete(":")}"

      def read(file)
        @file, @area, @first = file, nil, true
        Kernel.load(file, Vocabulary)
      rescue Error
        raise
      rescue NameError, ArgumentError, TypeError => error   # a misspelt word, a missing or extra argument
        line = error.backtrace_locations&.find { it.path == file }&.lineno
        message =
          if (value = called_on(error))
            "#{error.name} is called on #{literal(value.first)}, which does not take it; a statement is " \
              "made of names, sentences and numbers as they are"
          elsif error.is_a?(NameError) && !Vocabulary.method_defined?(error.name)
            no_word(error.name)
          elsif error.is_a?(ArgumentError) then misused(error)
          else told(error)
          end
        raise Error, "#{@below.fetch(file)}:#{line}: #{message}"
      rescue SyntaxError => error
        raise Error, error.message
      rescue *ENDING => error
        placed(error, file, @open.last&.line)
        raise
      rescue Exception => error   # Ruby that is no sentence of a spec may raise anything
        line = error.backtrace_locations&.find { it.path == file }&.lineno
        raise Error, "#{@below.fetch(file)}:#{line}: this line cannot be read as a statement of a spec " \
                     "(#{raised(error)})"
      end

      # What was given wrong arguments: a word, which is a method of this file, or a method of Ruby's own, as in
      # "a".center. Anything else is Ruby of the spec's own that refuses.
      def misused(error)
        at = error.backtrace_locations&.first
        if at&.path == __FILE__
          "a name, a sentence or a number is missing, or there is something extra (#{told(error)})"
        elsif at&.label&.match?(/[#.]/)
          "Ruby's #{at.base_label} cannot be called so (#{told(error)}); a statement is made of names, sentences and " \
            "numbers as they are"
        else "this line cannot be read as a statement of a spec (#{raised(error)})"
        end
      end

      # The value, in a list of one, that a method Ruby does not find was called on, as in "a".nope; nil for a word with
      # nothing before it, which is called on the file itself, and for any other error.
      def called_on(error)
        [error.receiver] if error.is_a?(NoMethodError) && !(Vocabulary === error.receiver)
      rescue ArgumentError   # the error does not know it
        nil
      end

      # Is the word where it may stand?
      def stands!(word, here)
        outer   = @open.last&.word
        allowed = outer ? INSIDE.fetch(outer, []) : TOP
        where   = outer ? "inside #{outer}" : "at the top level"
        raise Error, "#{here}: #{word} does not stand #{where}; these do: #{allowed.join(", ")}" unless
          allowed.include?(word)
        raise Error, "#{here}: area stands once, as the first statement of the file" if word == :area && !@first
      end

      # Does it have a name, a sentence and options it knows?
      def placed!(word, args, opts, here)
        named = %i[scenario journey].include?(word) ? [args[0], args[1]] : [args[0]]
        sentence = %i[scenario journey].include?(word) ? args[2] : args[1]
        if NAMING.include?(word) && !(named.all?(Symbol) && sentence?(sentence))
          raise Error, "#{here}: #{word}: the name is a symbol (:name), and the sentence is a quoted string that " \
                       "is not empty"
        end

        raise Error, "#{here}: because: takes a quoted sentence that is not empty" unless
          opts[:because].nil? || sentence?(opts[:because])
        raise Error, "#{here}: source: takes a quoted sentence that is not empty" if
          word == :rule && list(opts[:source]).any? { String === it && !sentence?(it) }
        known = OPTIONS.fetch(word, []) + REASONS
        (FREE.include?(word) ? [] : opts.keys - known).each do |key|
          raise Error, "#{here}: #{word} does not take #{key}:.#{hint(key, known).sub(/:(\w+)\?/, '\1:?')} " \
                       "It takes: #{known.map { "#{it}:" }.join(", ")}"
        end
        misspelt!(word, opts, here)
        answered!(word, opts, here)
        empty!(word, opts, here)
        repeated!(word, args, opts, here)
      end

      # An option that says nothing would read as one left out. Under if: and unless: a check says which forms they
      # take; a default may be nothing, and so may the inputs of an example; a value of kinds and states needs its
      # sentence.
      def empty!(word, opts, here)
        given = FREE.include?(word) ? opts.slice(*REASONS) : opts.except(:if, :unless, :default)
        key, value = given.find { nothing?(_2) }
        return unless key

        raise Error, "#{here}: #{key}: #{literal(value)} says nothing; " \
                     "#{needed(word, key, opts) || "write what #{key}: takes, or leave it out"}"
      end

      # What a statement needs an option for, when it does not load without it; nil when it may be left out.
      def needed(word, key, opts)
        case [word, key]
        in [:journey, :through] then "journey needs through: [scenarios in order]"
        in [:action, :by] then "an action says who may: by: :who in the header, or allow :who in the block"
        in [:action | :event, *] if CRUD.include?(key) && opts.slice(*CRUD).values.all? { nothing?(it) }
          "#{word} needs exactly one of #{CRUD.map { "#{it}:" }.join(" ")}, with the name of a place, a thing or " \
            "an actor"
        in [:effect, :changes] if opts.keys.intersect?(%i[to sets clears])
          "to:, sets: and clears: need changes:, with the name of the thing they are about"
        else nil
        end
      end

      # A name that stands twice in one list, also in one inside { … }, or a condition that does. The names that kinds
      # and states introduce have an error of their own, and so has a list where one name goes; a journey may go
      # through one scenario twice.
      def repeated!(word, args, opts, here)
        named = %i[accessed_by allow].include?(word) ? { word => args } : {}
        named = named.merge(FREE.include?(word) ? opts.slice(*REASONS) : opts.except(*LOOSE.fetch(word, [])))
        named.except(*SINGLE).each do |said, value|
          lists = [value, *list(value).grep(Hash).flat_map(&:values)].grep(Array)
          twice = lists.filter_map do |all|   # a list right under if: or unless: holds conditions, not names alone
            conditions = %i[if unless].include?(said) && word != :step && all.equal?(value)
            all.select { conditions ? condition?(it) : Symbol === it }.tally.find { _2 > 1 }
          end.first&.first or next
          kind = { Symbol => "name", String => "sentence", Hash => "condition" }.fetch(twice.class)
          raise Error, "#{here}: #{said}: #{literal(twice)} stands twice in one statement or list; only one of " \
                       "them would count. Write each #{kind} once"
        end
      end

      # Has it one of the forms of a condition? What has none is said by the check that knows them.
      def condition?(value)
        Symbol === value || sentence?(value) || (Hash === value && value.any? && value.values.none? { nothing?(it) })
      end

      # On kinds and states every other key is a value, and on an example an input, so a misspelt because: or about:
      # would become one.
      def misspelt!(word, opts, here)
        return unless FREE.include?(word)

        known, one = word == :example ? [[:gives, *REASONS], "an input"] : [REASONS, "a value"]
        opts.each_key do |key|
          meant = slip(key) or next
          raise Error, "#{here}: #{word} does not take #{key}:. Did you mean #{meant}:? It takes: " \
                       "#{known.map { "#{it}:" }.join(", ")}, and #{one.split.last}s, but none of this name, so that " \
                       "a misspelt reason never becomes #{one}"
        end
      end

      # An argument is any expression of Ruby. What a statement says is made of names, sentences, numbers, and lists and
      # { … } of them, and data has a form for each; anything else stops here, before a check reads or shows it. So do
      # a range and a list without an end, but not in the values that are free (LOOSE, the inputs of an example).
      def plain!(word, args, opts, here)
        free = free(word, opts)
        [[word, args], [word, opts.keys], *opts].each do |said, value|
          loose = free.include?(said)
          wrong = (loose ? bounds(value) : atoms(value)).filter_map { foreign(it, code: word == :formula) }.first ||
                  (endless(value) unless loose)
          raise Error, "#{here}: #{said}: holds #{wrong}" if wrong
        end
      end

      # The options of a statement whose values are free: any value of the kinds a spec is made of.
      def free(word, opts) = word == :example ? opts.keys - REASONS : LOOSE.fetch(word, [])

      # Why something in a value is no name, sentence or number of a spec, in words, or nil when it is one.
      def foreign(value, code: false)
        return if code && Proc === value
        return "#{literal(value)}, an object of Ruby; a statement is made of names, sentences, numbers and lists of " \
               "them" unless plain?(value)
        return unless String === value || Symbol === value
        return "#{literal(value)}, which is no text in UTF-8; names and sentences are written in UTF-8" unless
          utf8?(value)

        unnamed(value) if Symbol === value
      end

      # Why a name is none, in words, or nil: nothing in it is seen, or something in it is not, so that it reads as
      # another name does. A line break in it is a space (one_line).
      def unnamed(name)
        return ":#{name.name.dump}, a name with nothing in it" unless seen?(name.name)

        hidden = one_line(name).name.scan(HIDDEN).uniq
        return if hidden.empty?

        ":#{name.name.inspect.gsub(HIDDEN) { it.dump[1...-1] }}, a name with a character that is not shown " \
          "(#{hidden.map { format("U+%04X", it.ord) }.join(", ")}); write the name without it"
      end

      # A text in another encoding counts too where it holds nothing but ASCII: it is the same text.
      def utf8?(text) = text.encoding == Encoding::UTF_8 ? text.to_s.valid_encoding? : text.to_s.ascii_only?

      # Why a value has no end, in words, or nil. around are the lists and hashes it stands in.
      def endless(value, around = [])
        return unless Array === value || Hash === value
        return "a #{Hash === value ? "{ … }" : "list"} that holds itself, so it has no end" if
          around.any? { it.equal?(value) }
        return "lists too deep in one another (more than #{Plain::DEPTH})" if around.size == Plain::DEPTH

        value.to_a.each { |held| endless(held, [*around, value])&.then { return it } }
        nil
      end

      # The answers a question may carry, neither of them a statement: recommended:, the answer the agent would choose,
      # on which nothing is built; assumed:, what the code does meanwhile, though nobody has decided it. Checked after
      # the options a word does not take, so that a rule with recommended: is told that it takes none. Each is
      # a sentence, also when it is given as nil, and a question carries one of them at most.
      def answered!(word, opts, here)
        return unless word == :question

        given = OPTIONS.fetch(:question).select { opts.key?(it) }
        given.each do |key|
          raise Error, "#{here}: #{key}: takes a quoted sentence that is not empty" unless
            sentence?(opts[key])
        end
        raise Error, "#{here}: question takes recommended: or assumed:, not both: recommended: is an answer nothing " \
                     "is built on, assumed: what the code already does" if given.size > 1
      end
  end
end

require_relative "vademecum/book"
require_relative "vademecum/gaps"
require_relative "vademecum/facts"
require_relative "vademecum/answers"
require_relative "vademecum/draw"
require_relative "vademecum/sketch"
require_relative "vademecum/page"
require_relative "vademecum/cases"
require_relative "vademecum/tests"
require_relative "vademecum/data"
