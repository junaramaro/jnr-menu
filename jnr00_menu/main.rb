# encoding: UTF-8
# SketchUp cannot move or remove a menu once it exists. So when a JNR plugin asks
# for the Extensions menu, it is handed the JNR submenu instead. Every other
# plugin gets the normal menu. Toolbars and right-click menus are not touched.
require_relative 'updates'
require_relative 'startup'

module JNRMenu
  TITLE = 'JNR'.freeze

  # Files and folders in Plugins that belong in the group. Anything whose name
  # starts with "jnr" is included, so new JNR plugins join by themselves.
  # Add other names here, separated by |.
  MEMBERS = /\A(?:jnr[^\/]*|site_survey_tools)(?:\/|\.rb)/i

  def self.member?(path)
    file = path.to_s.dup.force_encoding('UTF-8').scrub('?').tr('\\', '/')
    root = PLUGINS.scrub('?') + '/'
    return false unless file.downcase.start_with?(root.downcase)
    !(file[root.length..-1] =~ MEMBERS).nil?
  end

  def self.extensions_menu?(name)
    %w[plugins extensions].include?(name.to_s.downcase)
  end

  module Redirect
    def menu(*args)
      original = super
      return original unless args.empty? || JNRMenu.extensions_menu?(args[0])
      from = caller_locations(1, 1)
      return original unless from && from[0] && JNRMenu.member?(from[0].path)
      JNRMenu.submenu(original)
    rescue StandardError => e
      # Grouping must never stop a plugin from loading.
      puts "JNR Menu: #{e.class}: #{e.message}"
      original || super
    end
  end

  def self.submenu(extensions_menu)
    @submenu ||= extensions_menu.add_submenu(TITLE).tap do |menu|
      menu.add_item('Check for Updates...') { Updates.show }
      menu.add_separator
    end
  end

  unless file_loaded?(__FILE__)
    # Made at once, so that plugins can be turned on again when all of them are off.
    submenu(UI.menu('Extensions'))
    UI.singleton_class.send(:prepend, Redirect)
    Startup.watch
    file_loaded(__FILE__)
  end
end
