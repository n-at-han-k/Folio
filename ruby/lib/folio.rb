# frozen_string_literal: true

# Folio - A beautiful markdown note-taking application
# Ruby GTK4 port
#
# Copyright 2022 Zagura, 2024 Greg Ross
# Ruby port 2024
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.

require 'gi'

# Load GTK4 and related libraries
Gi.require_version('Gtk', '4.0')
Gi.require_version('Adw', '1')
Gi.require_version('GtkSource', '5')
Gi.require_version('Gio', '2.0')
Gi.require_version('GLib', '2.0')
Gi.require_version('Pango', '1.0')
Gi.require_version('Gdk', '4.0')

require 'gtk4'
require 'adw'
require 'gtksource5'

module Folio
  APP_ID = 'com.toolstack.Folio'
  VERSION = '25.02'
  APP_NAME = 'Folio'
  RESOURCE_PATH = '/com/toolstack/Folio'

  class << self
    attr_accessor :settings, :window_state_settings, :theme_settings
  end

  def self.init_settings
    @settings = Gio::Settings.new(APP_ID)
    @window_state_settings = Gio::Settings.new("#{APP_ID}.WindowState")
    @theme_settings = Gio::Settings.new("#{APP_ID}.Theme")
  end
end

# Load Folio modules
require_relative 'folio/strings'
require_relative 'folio/color'
require_relative 'folio/util/file_utils'
require_relative 'folio/util/fuzzy_matching'
require_relative 'folio/util/natural_collate'
require_relative 'folio/notebook_icon_type'
require_relative 'folio/notebook_info'
require_relative 'folio/note'
require_relative 'folio/note_container'
require_relative 'folio/notebook'
require_relative 'folio/local_notebook'
require_relative 'folio/trashed_notebook'
require_relative 'folio/trash'
require_relative 'folio/provider'
require_relative 'folio/ui/widgets/markdown/markdown_buffer'
require_relative 'folio/ui/widgets/markdown/markdown_view'
require_relative 'folio/ui/widgets/fuzzy_string_sorter'
require_relative 'folio/ui/widgets/theme_selector'
require_relative 'folio/ui/widgets/notebook_preview'
require_relative 'folio/ui/edit_view/toolbar'
require_relative 'folio/ui/edit_view/edit_view'
require_relative 'folio/ui/window/notebooks_bar'
require_relative 'folio/ui/window/note_card'
require_relative 'folio/ui/window/window_model'
require_relative 'folio/ui/window/window'
require_relative 'folio/ui/preferences/preferences_window'
require_relative 'folio/ui/popup/notebook_create_popup'
require_relative 'folio/ui/popup/note_create_popup'
require_relative 'folio/ui/popup/markdown_cheatsheet'
require_relative 'folio/application'
