# encoding: UTF-8
# JNR Menu for SketchUp 2017 and later.
# The "00" in the file name matters: SketchUp loads plugins in name order, and
# this one has to load before the other JNR plugins to catch their menus.
require 'sketchup.rb'
require 'extensions.rb'

module JNRMenu
  VERSION = '1.4.0'.freeze unless const_defined?(:VERSION, false)

  if Sketchup.version.to_i < 17
    UI.messagebox('JNR Menu needs SketchUp 2017 or newer, so it was not loaded.')
  elsif !file_loaded?(__FILE__)
    dir = __dir__.dup
    dir.force_encoding('UTF-8')
    # The Plugins folder, used to tell which plugin is asking for a menu.
    PLUGINS = dir.tr('\\', '/').chomp('/').freeze
    ext = SketchupExtension.new('JNR Menu', File.join(dir, 'jnr00_menu', 'main'))
    ext.description = 'Puts the menus of all JNR plugins under one JNR entry in the Extensions menu, updates or adds them from GitHub, and turns them on or off.'
    ext.version = VERSION
    ext.creator = 'JNR'
    ext.copyright = '2026 JNR'
    Sketchup.register_extension(ext, true)
    file_loaded(__FILE__)
  end
end
