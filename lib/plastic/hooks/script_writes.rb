# frozen_string_literal: true

module Plastic
  module Hooks
    # Whether the text of a script shows a call that writes a file or runs a command, and the words of it that look
    # like paths. A script that shows no such call writes nothing the guard can see.
    module ScriptWrites
      CALLS = [
        /\b(?:File|IO|Pathname)\s*\.\s*(?:write|binwrite|delete|unlink|rename|truncate|symlink|link|chmod|chown)\b/,
        /\bFileUtils\b|\bDir\s*\.\s*(?:mkdir|rmdir|delete|unlink)\b|\bshutil\b|\bsubprocess\b|\bchild_process\b/,
        /\.(?:write|write_text|write_bytes|writelines|binwrite|touch|mkdir|makedirs|rmdir|rename|unlink|truncate|symlink_to)\b/,
        /\bos\s*\.\s*(?:remove|unlink|rename|replace|rmdir|removedirs|makedirs|mkdir|system|truncate|symlink|link|chmod|popen)\b/,
        /\b(?:writeFile|appendFile|copyFile|createWriteStream|rmSync|rmdir|unlink|rename|mkdir|truncate|symlink|chmod|chown|utime)\w*\b/,
        /\b(?:system|exec|execSync|spawn|spawnSync|popen|Open3|qx|syscall)\b|%x[(\[{<|!]|\bdo shell script\b|\bBun\.write\b/,
        /(?<!`)`[^`\n]+`(?!`)|\bDeno\.write/,
        /(?:,|\b(?:mode|flags?)\s*[=:])\s*(["'])(?:[wax]|r\+)[+bt]*\1|\b(?:O_)?(?:WRONLY|CREAT|APPEND|TRUNC|RDWR)\b/,
        %r{(["'])(?:\+<|\+?>>?|\|-|-\|)\1|\bopen\b[^;\n]*(?:["'](?:\+?>|\s*\|\s*[\w$./~])|\s\|["'])}
      ].freeze
      # An awk program writes when it prints to a file or a command, or runs a command.
      AWK = /\bprintf?\b[^;}]*[>|]|\bsystem\s*\(/
      LITERAL = /"((?:\\.|[^"\\])*)"|'((?:\\.|[^'\\])*)'|%[qQwWx]?(?:\(([^)]*)\)|\[([^\]]*)\]|\{([^}]*)\}|<([^>]*)>)/
      ROOTED = %r{(?<![\w.])~?/[^\s'"`;,(){}\[\]<>|]+}
      PATH = %r{[/.*?]|\A[~$]}
      NAME = /\A[A-Za-z_]\w*\z/

      # Whether the script shows a write call; `language` is :awk for an awk program.
      def self.writes?(text, language = :program)
        (language == :awk) ? text.match?(AWK) : CALLS.any? { |call| text.match?(call) }
      end

      # The words of the script that look like paths: each word of its strings, %q(...) and %w[...] included, with a
      # slash, a dot or a glob in it or a ~ or $ before it, and each rooted word outside its strings. A file mode such
      # as > before a word is dropped.
      def self.words(text)
        quoted = text.scan(LITERAL).flat_map { |pair| pair.compact.first.split }.map { |word| word.sub(/\A[+<>|]+/, "") }
        [*quoted.grep(PATH), *text.gsub(LITERAL, " ").scan(ROOTED)].uniq
      end

      # The values of the variables in `values` that the script names, such as the F of ENV["F"].
      def self.variables(text, values)
        values.select { |name, _| name.match?(NAME) && text.match?(/\b#{name}\b/) }.values.flatten.flat_map { |value| [value, *value.split] }.uniq
      end
    end
  end
end
