# encoding: UTF-8
require 'json'
require 'tmpdir'
require_relative 'archive'

module JNRMenu
  # Extensions > JNR > Check for Updates.
  # The newest version is the VERSION in the plugin's loader file on GitHub, and
  # its install file is dist/<plugin>_<version>.rbz in the same repository.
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
    PATIENCE = 30 # seconds

    Item = Struct.new(:id, :name, :have, :latest, :state, :note)

    class << self
      def show
        if @dialog && @dialog.visible?
          @dialog.bring_to_front
          return check
        end
        @dialog = UI::HtmlDialog.new(
          dialog_title: 'JNR Updates', preferences_key: 'JNRMenu_Updates', style: UI::HtmlDialog::STYLE_DIALOG,
          width: 700, height: 600, min_width: 520, min_height: 320, resizable: true
        )
        @dialog.add_action_callback('ready') { |_| check }
        @dialog.add_action_callback('check') { |_| check }
        @dialog.add_action_callback('update') { |_, id| update([id]) }
        @dialog.add_action_callback('update_all') { |_| update(items.select { |i| i.state == 'update' }.map(&:id)) }
        @dialog.add_action_callback('github') { |_, id| open_github(id) }
        @dialog.set_file(File.join(__dir__.dup.force_encoding('UTF-8'), 'updates.html'))
        @dialog.show
      end

      # ---- checking ----------------------------------------------------------

      def check
        return if @busy
        @items = installed
        @waiting = @items.size
        @busy = @waiting > 0
        render
        @items.each do |item|
          get("#{RAW}/#{repo(item.id)}/HEAD/#{item.id}.rb") do |status, body|
            judge(item, status, body)
            @waiting -= 1
            @busy = false if @waiting.zero?
            render
          end
        end
      end

      def judge(item, status, body)
        item.latest = status == 200 ? version_in(body) : nil
        item.state =
          if item.latest
            restart?(item) && compare(item.latest, item.have) <= 0 ? 'restart' : %w[current update newer][compare(item.latest, item.have)]
          elsif status == 404 then 'missing'
          else 'failed'
          end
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
        ext = Sketchup.extensions.find { |e| File.basename(e.extension_path.to_s.tr('\\', '/'), '.*') == item.id }
        !ext.nil? && ext.loaded? && ext.version.to_s != item.have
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
        queue = ids.map { |id| items.find { |i| i.id == id } }.compact.select { |i| %w[update error].include?(i.state) }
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
        get("#{RAW}/#{repo(item.id)}/HEAD/dist/#{file}") do |status, body|
          begin
            raise Archive::Bad, "#{file} is not in the dist folder on GitHub yet." if status == 404
            raise Archive::Bad, 'The download failed. Check the internet connection and try again.' unless status == 200
            Archive.check(body, item.id, item.latest)
            install(item, body, file)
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

      def install(item, body, file)
        model = Sketchup.active_model
        model.select_tool(nil) if model
        Dir.mktmpdir do |dir|
          path = File.join(dir, file)
          File.binwrite(path, body)
          Sketchup.install_from_archive(path, false)
        end
        item.have = on_disk(item.id) || item.have
        raise Archive::Bad, "SketchUp did not install it. Version #{item.have} is still there." unless item.have == item.latest
        item.state = 'restart'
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
      def get(url)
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
        timer = UI.start_timer(PATIENCE, false) do
          timer = nil
          finish.call(0, nil)
          request.cancel
        end
        request.start { |_, response| finish.call(response ? response.status_code.to_i : 0, response && response.body) }
      end

      def render
        return unless @dialog && @dialog.visible?
        data = { busy: @busy ? true : false, items: items.map(&:to_h) }
        @dialog.execute_script("render(#{JSON.generate(data)})")
      end
    end
  end
end
