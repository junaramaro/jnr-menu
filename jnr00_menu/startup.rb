# encoding: UTF-8

module JNRMenu
  # Looks for updates once when SketchUp starts, and opens the window only for
  # news: once for each new version, and again after a week if it is still not
  # installed. Without internet, nothing is shown.
  module Startup
    SECTION = 'JNRMenu'.freeze
    KEY = 'check_at_startup'.freeze
    WEEK = 7 * 24 * 60 * 60
    CALM = 8    # seconds after the first model is there, so that starting stays quick
    LATEST = 60 # seconds, when SketchUp does not report a model

    # Reports the first model, which comes after the Welcome window.
    class Watch < Sketchup::AppObserver
      def expectsStartupModelNotifications
        true
      end

      def onNewModel(_model)
        Startup.soon
      end

      def onOpenModel(_model)
        Startup.soon
      end
    end

    class << self
      def on?
        Sketchup.read_default(SECTION, KEY, true) != false
      end

      def on=(value)
        Sketchup.write_default(SECTION, KEY, value ? true : false)
      end

      def watch
        @watch = Watch.new
        Sketchup.add_observer(@watch)
        UI.start_timer(LATEST, false) { look }
      end

      def soon
        return if @planned
        @planned = true
        UI.start_timer(CALM, false) { look }
      end

      def news?(list)
        waiting = names(list)
        return false if waiting.empty?
        known = Sketchup.read_default(SECTION, 'told', '').to_s.split('|')
        ago = Time.now.to_i - Sketchup.read_default(SECTION, 'told_at', 0).to_i
        !(waiting - known).empty? || ago >= WEEK || ago < 0
      end

      # The window has shown these updates, so they are no news at the next start.
      def told(list)
        waiting = names(list)
        return if waiting.empty?
        Sketchup.write_default(SECTION, 'told', waiting.join('|'))
        Sketchup.write_default(SECTION, 'told_at', Time.now.to_i)
      end

      def names(list)
        list.select { |i| i.state == 'update' }.map { |i| "#{i.id} #{i.latest}" }
      end

      # Keeps its own list, so that it never gets in the way of the window.
      def look
        return if @looked
        @looked = true
        return unless on?
        list = Updates.installed.select { |i| (ext = Updates.extension(i.id)) && ext.load_on_start? }
        left = list.size
        list.each do |item|
          Updates.get("#{Updates::RAW}/#{Updates.repo(item.id)}/HEAD/#{item.id}.rb") do |status, body|
            Updates.judge(item, status, body)
            left -= 1
            Updates.show if left.zero? && news?(list) && !Updates.open?
          end
        end
      rescue StandardError => e
        puts "JNR Menu: #{e.class}: #{e.message}"
      end
    end
  end
end
