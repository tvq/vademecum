# frozen_string_literal: true

module Vademecum
  # What the longer answers say, worked out before it is put into words: the prose (answers.rb) and the document of data
  # (data.rb) are both made from these values.
  class Book
    # What waits: the scenarios in progress and the drafts, each a Marked; every open question once, an Asked, those
    # with assumed: apart, in the order in which they hold work up.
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
  end
end
