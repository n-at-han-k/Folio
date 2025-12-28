# frozen_string_literal: true

module Folio
  module UI
    # Application preferences window
    class PreferencesWindow < Adw::PreferencesDialog
      def initialize(app, parent)
        super()

        @app = app
        @parent = parent

        self.title = 'Preferences'

        setup_pages
      end

      private

      def setup_pages
        # Appearance page
        appearance_page = Adw::PreferencesPage.new
        appearance_page.title = 'Appearance'
        appearance_page.icon_name = 'applications-graphics-symbolic'

        # Theme group
        theme_group = Adw::PreferencesGroup.new
        theme_group.title = 'Theme'

        # Color scheme
        theme_row = Adw::ComboRow.new
        theme_row.title = 'Color Scheme'
        theme_model = Gtk::StringList.new(['System', 'Light', 'Dark'])
        theme_row.model = theme_model

        current_scheme = Folio.theme_settings.get_enum('variant')
        theme_row.selected = case current_scheme
                             when 1 then 1 # Light
                             when 2 then 2 # Dark
                             else 0 # System
                             end

        theme_row.signal_connect('notify::selected') do
          case theme_row.selected
          when 1
            Folio.theme_settings.set_enum('variant', 1)
          when 2
            Folio.theme_settings.set_enum('variant', 2)
          else
            Folio.theme_settings.set_enum('variant', 0)
          end
        end
        theme_group.add(theme_row)

        # OLED mode
        oled_row = Adw::SwitchRow.new
        oled_row.title = 'OLED Dark Mode'
        oled_row.subtitle = 'Use pure black in dark mode'
        Folio.settings.bind('theme-oled', oled_row, 'active', Gio::SettingsBindFlags::DEFAULT)
        theme_group.add(oled_row)

        appearance_page.add(theme_group)

        # Font group
        font_group = Adw::PreferencesGroup.new
        font_group.title = 'Fonts'

        # Primary font
        font_row = Adw::ActionRow.new
        font_row.title = 'Primary Font'
        font_row.subtitle = Folio.settings.get_string('note-font')

        font_button = Gtk::Button.new(label: 'Select')
        font_button.valign = Gtk::Align::CENTER
        font_button.signal_connect('clicked') do
          show_font_dialog(font_row, 'note-font')
        end
        font_row.add_suffix(font_button)
        font_group.add(font_row)

        # Monospace font
        mono_row = Adw::ActionRow.new
        mono_row.title = 'Monospace Font'
        mono_row.subtitle = Folio.settings.get_string('note-font-monospace')

        mono_button = Gtk::Button.new(label: 'Select')
        mono_button.valign = Gtk::Align::CENTER
        mono_button.signal_connect('clicked') do
          show_font_dialog(mono_row, 'note-font-monospace')
        end
        mono_row.add_suffix(mono_button)
        font_group.add(mono_row)

        appearance_page.add(font_group)

        add(appearance_page)

        # Editor page
        editor_page = Adw::PreferencesPage.new
        editor_page.title = 'Editor'
        editor_page.icon_name = 'text-editor-symbolic'

        # Editor options group
        editor_group = Adw::PreferencesGroup.new
        editor_group.title = 'Editor Options'

        # Toolbar
        toolbar_row = Adw::SwitchRow.new
        toolbar_row.title = 'Show Toolbar'
        Folio.settings.bind('toolbar-enabled', toolbar_row, 'active', Gio::SettingsBindFlags::DEFAULT)
        editor_group.add(toolbar_row)

        # Line numbers
        line_numbers_row = Adw::SwitchRow.new
        line_numbers_row.title = 'Show Line Numbers'
        Folio.settings.bind('show-line-numbers', line_numbers_row, 'active', Gio::SettingsBindFlags::DEFAULT)
        editor_group.add(line_numbers_row)

        # Cheatsheet button
        cheatsheet_row = Adw::SwitchRow.new
        cheatsheet_row.title = 'Show Cheatsheet Button'
        Folio.settings.bind('cheatsheet-enabled', cheatsheet_row, 'active', Gio::SettingsBindFlags::DEFAULT)
        editor_group.add(cheatsheet_row)

        # Auto-save
        autosave_row = Adw::SwitchRow.new
        autosave_row.title = 'Auto-save'
        autosave_row.subtitle = 'Automatically save notes every 5 seconds'
        Folio.settings.bind('enable-autosave', autosave_row, 'active', Gio::SettingsBindFlags::DEFAULT)
        editor_group.add(autosave_row)

        editor_page.add(editor_group)

        # URL detection group
        url_group = Adw::PreferencesGroup.new
        url_group.title = 'URL Detection'

        url_row = Adw::ComboRow.new
        url_row.title = 'URL Detection Level'
        url_model = Gtk::StringList.new([
          Strings::URL_DETECTION_AGGRESSIVE,
          Strings::URL_DETECTION_STRICT,
          Strings::URL_DETECTION_DISABLED
        ])
        url_row.model = url_model
        url_row.selected = Folio.settings.get_int('url-detection-level')
        url_row.signal_connect('notify::selected') do
          Folio.settings.set_int('url-detection-level', url_row.selected)
        end
        url_group.add(url_row)

        editor_page.add(url_group)

        add(editor_page)

        # Storage page
        storage_page = Adw::PreferencesPage.new
        storage_page.title = 'Storage'
        storage_page.icon_name = 'folder-symbolic'

        # Directories group
        dir_group = Adw::PreferencesGroup.new
        dir_group.title = 'Directories'

        # Notes directory
        notes_dir_row = Adw::ActionRow.new
        notes_dir_row.title = 'Notes Directory'
        notes_dir_row.subtitle = Folio.settings.get_string('notes-dir')

        notes_dir_button = Gtk::Button.new(label: 'Select')
        notes_dir_button.valign = Gtk::Align::CENTER
        notes_dir_button.signal_connect('clicked') do
          show_folder_dialog(notes_dir_row, 'notes-dir')
        end
        notes_dir_row.add_suffix(notes_dir_button)
        dir_group.add(notes_dir_row)

        # Trash directory
        trash_dir_row = Adw::ActionRow.new
        trash_dir_row.title = 'Trash Directory'
        trash_dir_row.subtitle = Folio.settings.get_string('trash-dir')

        trash_dir_button = Gtk::Button.new(label: 'Select')
        trash_dir_button.valign = Gtk::Align::CENTER
        trash_dir_button.signal_connect('clicked') do
          show_folder_dialog(trash_dir_row, 'trash-dir')
        end
        trash_dir_row.add_suffix(trash_dir_button)
        dir_group.add(trash_dir_row)

        storage_page.add(dir_group)

        add(storage_page)
      end

      def show_font_dialog(row, setting_key)
        dialog = Gtk::FontDialog.new
        dialog.choose_font(@parent, nil, nil) do |_dialog, result|
          begin
            font = dialog.choose_font_finish(result)
            if font
              font_desc = font.describe.to_s
              Folio.settings.set_string(setting_key, font_desc)
              row.subtitle = font_desc
            end
          rescue StandardError
            # Dialog cancelled
          end
        end
      end

      def show_folder_dialog(row, setting_key)
        dialog = Gtk::FileDialog.new
        dialog.select_folder(@parent, nil) do |_dialog, result|
          begin
            folder = dialog.select_folder_finish(result)
            if folder
              path = folder.path
              Folio.settings.set_string(setting_key, path)
              row.subtitle = path
            end
          rescue StandardError
            # Dialog cancelled
          end
        end
      end
    end
  end
end
