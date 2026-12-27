# encoding: UTF-8
require 'json'

module JNRMenu
  # What changed in each version, from the release notes on GitHub. Versions
  # without notes are described by their commits, such as "1.9.2: update from a file".
  module Changes
    NUMBER = /\d+(?:\.\d+)+/
    # Parts of release notes that say nothing about what changed.
    ASIDE = /\A(?:how to )?(?:install|installing|installation|update|upgrade|upgrading|tested|download)\b/i

    module_function

    # { version => text }, or nil when the answer is no use.
    def from_releases(body)
      parse(body).each_with_object({}) do |r, out|
        next if r['draft']
        version = r['tag_name'].to_s[/\Av?(#{NUMBER})\z/, 1]
        text = tidy(r['body'])
        out[version] = text if version && !text.empty?
      end
    rescue JSON::ParserError, TypeError, NoMethodError
      nil
    end

    def from_commits(body)
      parse(body).each_with_object({}) do |c, out|
        first = c['commit']['message'].to_s.lines.first.to_s.strip
        if first =~ /\Av?(#{NUMBER}):\s*(.+)\z/ then version, text = $1, $2
        elsif first =~ /\A(.+?)\s*\(v?(#{NUMBER})\)\z/ then text, version = $1, $2
        else next
        end
        text = text[0].upcase + text[1..-1]
        out[version] = [out[version], "- #{text}"].compact.join("\n")
      end
    rescue JSON::ParserError, TypeError, NoMethodError
      nil
    end

    def parse(body)
      JSON.parse(body.to_s.dup.force_encoding('UTF-8'))
    end

    # For an update: every version after the installed one. Otherwise the newest.
    def pick(notes, have, latest)
      known = notes.keys.select { |v| Updates.compare(v, latest) <= 0 }.sort { |a, b| Updates.compare(b, a) }
      newer = have ? known.select { |v| Updates.compare(v, have) > 0 } : []
      (newer.empty? ? known.first(1) : newer.first(10)).map { |v| { version: v, text: notes[v] } }
    end

    # Simple text: "# " starts a heading and "- " a point. The rest of the
    # Markdown is taken out, and so are the parts on installing and testing.
    def tidy(text)
      skip = false
      lines = text.to_s.gsub("\r", '').gsub(/<!--.*?-->/m, '').lines.map do |line|
        plain = strip(line)
        if line =~ /\A\s*#+\s/ || line =~ /\A\s*(\*\*|__)[^*_]+\1:?\s*\z/ # a heading
          plain = plain.sub(/:\z/, '')
          skip = !(plain =~ ASIDE).nil?
          skip ? nil : "# #{plain}"
        elsif skip || line =~ /\A\s*!\[/ || plain =~ /\A(?:install|tested|download)\s*:/i then nil
        elsif line =~ /\A\s*(?:[-*+]|\d+\.)\s+/ then "- #{plain}"
        else plain
        end
      end
      lines.compact.join("\n").gsub(/\n{3,}/, "\n\n").strip[0, 4000]
    end

    def strip(line)
      line.strip.sub(/\A#+\s*/, '').sub(/\A(?:[-*+]|\d+\.)\s+/, '')
          .gsub(/!\[[^\]]*\]\([^)]*\)/, '').gsub(/\[([^\]]+)\]\([^)]*\)/, '\1')
          .gsub(/(\*\*|__|`)/, '').gsub(/<[^>]+>/, '').strip
    end
  end
end
