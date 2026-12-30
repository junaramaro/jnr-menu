# encoding: UTF-8
require 'json'
require 'tmpdir'
require_relative 'archive'
require_relative 'changes'

module JNRMenu
  # Extensions > JNR > Check for Updates.
  # The newest version is the VERSION in the plugin's loader file on GitHub, and
  # its install file is dist/<plugin>_<version>.rbz in the same repository.
  # Repositories of plugins that are not installed yet are offered as new ones.
  module Updates
    OWNER = 'junaramaro'.freeze
    # Repositories whose name differs from the plugin's. For the others it is
    # the plugin's name with - for _, such as jnr-text-editor.
    REPOS = {
      'jnr_align' => 'jnr-align-distribute',
      'jnr_solid_doctor' => 'solid-doctor',
      'jnr00_menu' => 'jnr-menu'
    }.freeze
    RAW = "https://raw.githubusercontent.com/#{OWNER}".freeze
    LIST = "https://api.github.com/users/#{OWNER}/repos?per_page=100".freeze
    API = "https://api.github.com/repos/#{OWNER}".freeze
    SELF = 'jnr00_menu'.freeze
    PATIENCE = 30 # seconds
    DOWNLOAD = 180 # seconds, for slow connections

    Item = Struct.new(:id, :name, :have, :latest, :state, :note, :about, :changes)

    class << self
      def show
        if open?
          @dialog.bring_to_front
          return check
        end
        @dialog = UI::HtmlDialog.new(
          dialog_title: 'JNR Updates', preferences_key: 'JNRMenu_Updates', style: UI::HtmlDialog::STYLE_DIALOG,
          width: 780, height: 680, min_width: 600, min_height: 320, resizable: true
        )
        @dialog.add_action_callback('ready') { |_| check }
        @dialog.add_action_callback('check') { |_| check }
        @dialog.add_action_callback('update') { |_, id| update([id]) }
        @dialog.add_action_callback('update_all') { |_| update(items.select { |i| i.state == 'update' }.map(&:id)) }
        @dialog.add_action_callback('changes') { |_, id| changes(id) }
        @dialog.add_action_callback('switch') { |_, id, on| switch(id, on) }
        @dialog.add_action_callback('startup') { |_, on| Startup.on = on }
        @dialog.add_action_callback('github') { |_, id| open_github(id) }
        @dialog.set_file(File.join(__dir__.dup.force_encoding('UTF-8'), 'updates.html'))
        @dialog.show
      end

      def open?
        !@dialog.nil? && @dialog.visible?
      end

      # ---- checking ----------------------------------------------------------

      def check
        return if @busy
        @items = installed
        @unlisted = false
        @waiting = @items.size + 1
        @busy = true
        render
        @items.dup.each do |item|
          get("#{RAW}/#{repo(item.id)}/HEAD/#{item.id}.rb") do |status, body|
            judge(item, status, body)
            answered
          end
        end
        look_for_new
      end

      def answered
        @waiting -= 1
        @busy = false if @waiting.zero?
        render
        Startup.told(items) if @waiting.zero? && open?
      end

      # Goes through the public repositories for plugins that are not installed.
      def look_for_new
        get(LIST) do |status, body|
          found = status == 200 ? candidates(body) : nil
          @unlisted = found.nil?
          (found || []).each do |id, about|
            @waiting += 1
            get("#{RAW}/#{repo(id)}/HEAD/#{id}.rb") do |code, loader|
              add_new(id, about, loader) if code == 200
              @unlisted = true unless [200, 404].include?(code)
              answered
            end
          end
          answered
        end
      end

      # [[plugin, description]] of what could be a JNR plugin. Nil when the list is no use.
      def candidates(body)
        have = items.map { |i| i.id.downcase }
        list = JSON.parse(body.to_s.dup.force_encoding('UTF-8')).reject { |r| r['fork'] || r['archived'] }
        list = list.map { |r| [REPOS.key(r['name']) || r['name'].tr('-', '_'), r['description'].to_s] }
        list.select { |id, _| id =~ /\A\w+\z/ && JNRMenu.member?(File.join(PLUGINS, "#{id}.rb")) && !have.include?(id.downcase) }
      rescue JSON::ParserError, TypeError, NoMethodError
        nil
      end

      def add_new(id, about, loader)
        version = version_in(loader)
        return unless version # not a plugin
        name = loader.dup.force_encoding('UTF-8').scrub[/SketchupExtension\.new\(\s*(['"])(.+?)\1/, 2]
        item = Item.new(id, name || id, nil, version, 'new', nil, about)
        too_new(item, loader)
        items << item
        items.sort_by! { |i| [i.have ? 0 : 1, i.name.downcase] }
      end

      def judge(item, status, body)
        item.latest = status == 200 ? version_in(body) : nil
        item.state =
          if item.latest
            restart?(item) && compare(item.latest, item.have) <= 0 ? 'restart' : %w[current update newer][compare(item.latest, item.have)]
          elsif status == 404 then 'missing'
          else 'failed'
          end
        too_new(item, body) if item.state == 'update'
      end

      # A version made for a newer SketchUp is not offered, because it would not load.
      def too_new(item, loader)
        need = needs(loader)
        return if need.nil? || need <= year(Sketchup.version.to_i)
        item.state = 'needs'
        item.note = "Version #{item.latest} needs SketchUp #{need} or newer."
      end

      # The oldest SketchUp that a loader file accepts, such as 2020, or nil.
      def needs(loader)
        text = loader.to_s.dup.force_encoding('UTF-8').scrub
        found = text[/Sketchup\.version\.to_i\s*<\s*(\d+)/, 1] || text[/MIN_SKETCHUP\s*=\s*(\d+)/, 1]
        found && year(found.to_i)
      end

      def year(number)
        number < 100 ? number + 2000 : number
      end

      # Every registered plugin that belongs in the JNR menu.
      def installed
        list = Sketchup.extensions.select { |e| JNRMenu.member?(e.extension_path) }.map do |e|
          id = File.basename(e.extension_path.to_s.tr('\\', '/'), '.*')
          Item.new(id, e.name, on_disk(id) || e.version.to_s, nil, 'checking', nil)
        end
        list.uniq(&:id).sort_by { |i| i.name.downcase }
      end

      def on_disk(id)
        version_in(File.binread(File.join(PLUGINS, "#{id}.rb")))
      rescue SystemCallError
        nil
      end

      # The files are newer than what runs, until SketchUp is restarted.
      def restart?(item)
        running?(item.id) && extension(item.id).version.to_s != item.have
      end

      def version_in(text)
        text.to_s.dup.force_encoding('UTF-8').scrub[/^\s*VERSION = '(\d+(?:\.\d+)+)'/, 1]
      end

      def compare(a, b)
        x, y = [a, b].map { |v| v.to_s.split('.').map(&:to_i) }
        n = [x.size, y.size].max
        (x + [0] * (n - x.size)) <=> (y + [0] * (n - y.size))
      end

      # ---- updating ----------------------------------------------------------

      def update(ids)
        return if @busy
        queue = ids.map { |id| items.find { |i| i.id == id } }.compact.select { |i| %w[update error new].include?(i.state) }
        return if queue.empty?
        @busy = true
        following(queue)
      end

      def following(queue)
        item = queue.shift
        unless item
          @busy = false
          return render
        end
        item.state = 'working'
        item.note = nil
        render
        file = "#{item.id}_#{item.latest}.rbz"
        get("#{RAW}/#{repo(item.id)}/HEAD/dist/#{file}", DOWNLOAD) do |status, body|
          begin
            raise Archive::Bad, "#{file} is not in the dist folder on GitHub yet." if status == 404
            raise Archive::Bad, 'The download failed. Check the internet connection and try again.' unless status == 200
            install(item, body, file, Archive.check(body, item.id, item.latest))
          rescue Archive::Bad => e
            item.state = 'error'
            item.note = e.message
          rescue StandardError, Interrupt => e
            item.state = 'error'
            item.note = "SketchUp could not install it: #{e.message}"
          end
          following(queue)
        end
      end

      # The files that are replaced are kept until the new ones are all in place.
      # If anything goes wrong they are put back, so a plugin is never left broken.
      def install(item, body, file, files)
        kept = files.keys.map { |name| [name, read(name)] }.to_h
        fresh = item.have.nil?
        off = !fresh && extension(item.id) && !extension(item.id).load_on_start?
        model = Sketchup.active_model
        model.select_tool(nil) if model
        hand_over(body, file)
        whole = files.all? { |name, content| read(name) == content }
        raise Archive::Bad, 'It was not installed completely.' unless whole
        item.have = on_disk(item.id) || item.have
        extension(item.id).uncheck if off && extension(item.id).load_on_start? # stays off
        # SketchUp starts a new plugin right away, but an updated one after a restart.
        item.state = if fresh then running?(item.id) ? 'installed' : 'restart'
                     else running?(item.id) ? 'restart' : 'current'
                     end
      rescue Exception => e # rubocop:disable Lint/RescueException
        # SketchUp raises a plain Exception when it cannot install a file.
        put_back(kept || {})
        raise if e.is_a?(SystemExit) || e.is_a?(NoMemoryError)
        item.have = on_disk(item.id)
        why = e.is_a?(Archive::Bad) ? e.message : "SketchUp could not install it (#{e.message})."
        raise Archive::Bad, "#{why} #{item.have ? "You still have version #{item.have}." : 'Nothing was added.'}"
      end

      def hand_over(body, file)
        done = false
        Dir.mktmpdir do |dir|
          path = File.join(dir, file)
          File.binwrite(path, body)
          Sketchup.install_from_archive(path, false)
          done = true
        end
      rescue SystemCallError
        raise unless done # only the temporary file could not be removed
      end

      def read(name)
        File.binread(File.join(PLUGINS, name))
      rescue SystemCallError
        nil
      end

      def put_back(kept)
        kept.each do |name, content|
          next if read(name) == content
          path = File.join(PLUGINS, name)
          content ? File.binwrite(path, content) : File.delete(path)
        end
      rescue SystemCallError => e
        puts "JNR Menu: #{e.message}"
      end

      def running?(id)
        ext = extension(id)
        !ext.nil? && ext.loaded?
      end

      def extension(id)
        Sketchup.extensions.find { |e| File.basename(e.extension_path.to_s.tr('\\', '/'), '.*') == id }
      end

      # ---- what changed ------------------------------------------------------

      # Asked for one plugin at a time, because GitHub limits how often it answers.
      def changes(id)
        item = items.find { |i| i.id == id }
        return unless item && item.latest && !item.changes.is_a?(Array) && item.changes != 'loading'
        item.changes = 'loading'
        render
        get("#{API}/#{repo(id)}/releases?per_page=50") do |status, body|
          notes = status == 200 ? Changes.from_releases(body) : nil
          if notes && notes.key?(item.latest)
            told(item, notes)
          else # no notes for the newest version
            get("#{API}/#{repo(id)}/commits?per_page=100") do |code, list|
              commits = code == 200 ? Changes.from_commits(list) : nil
              told(item, notes || commits ? (commits || {}).merge(notes || {}) : nil)
            end
          end
        end
      end

      def told(item, notes)
        item.changes = notes ? Changes.pick(notes, item.have, item.latest) : 'failed'
        render
      end

      # ---- on and off --------------------------------------------------------

      # On works at once. Off works from the next start, because SketchUp cannot
      # take a running plugin out.
      def switch(id, on)
        ext = extension(id)
        if ext && id != SELF && !@busy
          on ? ext.check : ext.uncheck
        end
      rescue StandardError => e
        item = items.find { |i| i.id == id }
        item.note = "SketchUp could not turn it #{on ? 'on' : 'off'}: #{e.message}" if item
      ensure
        render
      end

      # What the window needs to know about one row.
      def row(item)
        ext = item.have && extension(item.id)
        item.to_h.merge(on: ext ? ext.load_on_start? : nil, running: ext ? ext.loaded? : nil, fixed: item.id == SELF)
      end

      # ---- small things ------------------------------------------------------

      def items
        @items ||= []
      end

      def repo(id)
        REPOS[id] || id.tr('_', '-')
      end

      def open_github(id)
        item = items.find { |i| i.id == id }
        UI.openURL("https://github.com/#{OWNER}/#{repo(id)}") if item && item.latest
      end

      # Calls back once with the status (0 when there was no answer) and the body.
      def get(url, patience = PATIENCE)
        @requests ||= []
        request = Sketchup::Http::Request.new(url, Sketchup::Http::GET)
        done = false
        timer = nil
        finish = lambda do |status, body|
          next if done
          done = true
          UI.stop_timer(timer) if timer
          @requests.delete(request)
          yield status, body
        end
        @requests << request # or Ruby may clear it away while it runs
        timer = UI.start_timer(patience, false) do
          timer = nil
          finish.call(0, nil)
          request.cancel
        end
        request.start { |_, response| finish.call(response ? response.status_code.to_i : 0, response && response.body) }
      end

      def render
        return unless open?
        data = { busy: @busy ? true : false, unlisted: @unlisted ? true : false, startup: Startup.on?, items: items.map { |i| row(i) } }
        @dialog.execute_script("render(#{JSON.generate(data).gsub("\u2028", ' ').gsub("\u2029", ' ')})")
      end
    end
  end
end
