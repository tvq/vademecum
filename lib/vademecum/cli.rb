# frozen_string_literal: true

# vademecum: asks a spec written in the words of docs/words.md. bin/vademecum runs this file with the Ruby it found:
# the Ruby 4.0 that mise has installed, or else ruby on the path; it needs Ruby 3.4 or newer and no gems
# beyond what comes with Ruby.
# DIR, the last argument, is the directory of the spec or one file; without it, vademecum/ in the current directory.
# Exit codes: 0 answered (also "not stated"), 1 the spec does not load, 2 the spec does not know a name, 64 usage,
# 69 vademecum cannot run here (the message says why), 73 the page could not be written, 74 the answer could not be
# written to the output.
#
# Whatever ruby is on the path may read this file, and Ruby parses a whole file before it runs a line of it. So all
# of this file is in syntax that old Rubies parse (a test checks it), and the rest of vademecum, written in current
# Ruby, is required only after the version check.
if (RUBY_VERSION.split(".").map(&:to_i) <=> [3, 4]) < 0
  require "rbconfig"
  # Not warn: with warnings off (-W0, perhaps from RUBYOPT) it prints nothing.
  $stderr.puts "vademecum cannot run here: it needs Ruby 3.4 or newer and found Ruby #{RUBY_VERSION} at " \
               "#{RbConfig.ruby}."
  $stderr.puts "This is a one-time setup, not a mistake in the spec or in vademecum: with mise, run " \
               "\"mise install ruby@4.0\"; without mise, put a Ruby 3.4 or newer on the path."
  exit 69
end

# A signal (Ctrl-C) ends the program wherever it comes, as it ends any other: by the signal itself, without Ruby's
# backtrace. The last line runs only where the signal is one that ends nothing.
begin
  require_relative "command_line"

  exit Vademecum::CommandLine.run(ARGV)
rescue NoMemoryError   # while the program starts; after that the command line says it, with the place in the spec
  $stderr.puts "vademecum cannot run here: Ruby ran out of memory. This is not a mistake in the spec."
  exit 69
rescue SignalException => error
  begin
    trap(error.signo, "SYSTEM_DEFAULT")
  rescue ArgumentError
    nil   # one that Ruby keeps for itself, or that nobody can take: it ends the program as it is
  end
  Process.kill(error.signo, Process.pid)
  sleep 1
  exit 128 + error.signo
end
