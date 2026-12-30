# encoding: UTF-8
require 'zlib'

module JNRMenu
  # Looks through an .rbz before SketchUp installs it. Nothing in it is run.
  module Archive
    class Bad < StandardError; end
    MOST = 50 * 1024 * 1024
    DAMAGED = 'The download is damaged. Try again.'.freeze

    module_function

    # The files in it. Raises Bad unless it is a whole copy of this plugin in this version.
    def check(data, id, version)
      files = read(data)
      loader = "#{id}.rb"
      raise Bad, 'The file on GitHub is a different plugin.' unless files.key?(loader) && files.key?("#{id}/main.rb")
      extra = EXTRA.fetch(id, [])
      odd = files.keys.find { |n| !(n == loader || extra.include?(n) || n.start_with?("#{id}/")) || n.split('/').include?('..') }
      raise Bad, "The file on GitHub also contains #{odd}, which does not belong to this plugin." if odd
      found = JNRMenu::Updates.version_in(files[loader])
      raise Bad, "The file on GitHub is version #{found || 'unknown'}, not #{version}." unless found == version
      files
    end

    # Loaders that some plugins keep for their older names.
    EXTRA = { 'jnr_stair_railing' => %w[jnr_stair.rb jnr_railing.rb] }.freeze

    # { name => contents }, each checked against its checksum.
    def read(data)
      data = data.dup.force_encoding(Encoding::BINARY)
      tail = data.rindex("PK\x05\x06".b)
      raise Bad, DAMAGED unless data.start_with?('PK'.b) && tail && data.bytesize >= tail + 22
      count, _size, at = data[tail + 10, 10].unpack('vVV')
      whole = 0
      files = {}
      count.times do
        raise Bad, DAMAGED unless data[at, 4] == "PK\x01\x02".b
        way, crc, packed, full, long, extra, note, start = data[at + 10, 36].unpack('vx4VVVvvvx8V')
        name = data[at + 46, long].force_encoding('UTF-8').tr('\\', '/')
        at += 46 + long + extra + note
        whole += full
        raise Bad, 'The file on GitHub is too large.' if whole > MOST
        next if name.end_with?('/')
        skip = data[start + 26, 4].unpack('vv').inject(:+)
        body = data[start + 30 + skip, packed]
        body = Zlib::Inflate.new(-Zlib::MAX_WBITS).inflate(body) if way == 8
        raise Bad, DAMAGED unless body.bytesize == full && Zlib.crc32(body) == crc
        files[name] = body
      end
      files
    rescue Zlib::Error, NoMethodError, TypeError, ArgumentError
      raise Bad, DAMAGED
    end
  end
end
