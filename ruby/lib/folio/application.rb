# frozen_string_literal: true

module Folio
  # Main application class
  class Application < Adw::Application
    attr_reader :main_window

    def initialize
      super(
        application_id: APP_ID,
        flags: Gio::ApplicationFlags::HANDLES_COMMAND_LINE
      )

      @main_window = nil
      @black_css_provider = nil
      @black_hc_css_provider = nil

      setup_actions
      setup_accels
      setup_theme
    end

    def window_model
      @main_window&.window_model
    end

    def toast(message)
      @main_window&.toast(message)
    end

    protected

    def do_activate
      win = active_window
      if win.nil?
        @main_window = UI::Window.new(self)
        win = @main_window
      end

      update_theme
      win.present
    end

    def do_command_line(command_line)
      hold

      args = command_line.arguments
      # Simple argument handling - could be expanded
      activate

      release
      0
    end

    def do_shutdown
      @main_window&.window_model&.save_note(@main_window)
      super
    end

    private

    def setup_actions
      actions = {
        'new-note' => method(:on_new_note),
        'edit-note' => method(:on_edit_note),
        'delete-note' => method(:on_delete_note),
        'export-note' => method(:on_export_note),
        'new-notebook' => method(:on_new_notebook),
        'edit-notebook' => method(:on_edit_notebook),
        'delete-notebook' => method(:on_delete_notebook),
        'markdown-cheatsheet' => method(:on_markdown_cheatsheet),
        'empty-trash' => method(:on_empty_trash),
        'about' => method(:on_about),
        'preferences' => method(:on_preferences),
        'quit' => method(:on_quit)
      }

      actions.each do |name, callback|
        action = Gio::SimpleAction.new(name, nil)
        action.signal_connect('activate') { callback.call }
        add_action(action)
      end
    end

    def setup_accels
      set_accels_for_action('app.quit', ['<primary>q'])
      set_accels_for_action('app.preferences', ['<primary>comma'])
      set_accels_for_action('app.new-note', ['<primary>n'])
      set_accels_for_action('app.new-notebook', ['<primary><shift>n'])
      set_accels_for_action('app.edit-note', ['<primary>e'])
      set_accels_for_action('app.edit-notebook', ['<primary><shift>e'])

      set_accels_for_action('win.format-bold', ['<primary>b'])
      set_accels_for_action('win.format-italic', ['<primary>i'])
      set_accels_for_action('win.format-strikethrough', ['<primary>t'])
      set_accels_for_action('win.format-highlight', ['<primary>h'])
      set_accels_for_action('win.insert-link', ['<primary>k'])
      set_accels_for_action('win.insert-horizontal-rule', ['<primary>Return'])
      set_accels_for_action('win.toggle-sidebar', ['F9'])
      set_accels_for_action('win.search-notes', ['<primary>f'])
      set_accels_for_action('win.save-note', ['<primary>s'])
      set_accels_for_action('win.toggle-fullscreen', ['F11'])
      set_accels_for_action('win.zoom-in', ['<primary>plus', '<primary>KP_Add'])
      set_accels_for_action('win.zoom-out', ['<primary>minus', '<primary>KP_Subtract'])
    end

    def setup_theme
      # Bind theme settings
      Folio.theme_settings.bind('variant', style_manager, 'color-scheme', Gio::SettingsBindFlags::DEFAULT)

      style_manager.signal_connect('notify::dark') { update_theme }
      style_manager.signal_connect('notify::high-contrast') { update_theme }

      # Expand home directory in settings
      expand_settings_paths
    end

    def expand_settings_paths
      notes_dir = Folio.settings.get_string('notes-dir')
      trash_dir = Folio.settings.get_string('trash-dir')

      expanded_notes = FileUtils.expand_home_directory(notes_dir)
      expanded_trash = FileUtils.expand_home_directory(trash_dir)

      Folio.settings.set_string('notes-dir', expanded_notes) if notes_dir != expanded_notes
      Folio.settings.set_string('trash-dir', expanded_trash) if trash_dir != expanded_trash
    end

    def update_theme
      return unless active_window

      dark = style_manager.dark?
      high_contrast = style_manager.high_contrast?
      theme_oled = Folio.settings.get_boolean('theme-oled')
      display = active_window.display

      return unless display

      # Handle OLED black theme
      if dark && theme_oled
        unless @black_css_provider
          css = Gtk::CssProvider.new
          css.load_from_data(oled_css)
          Gtk::StyleContext.add_provider_for_display(display, css, Gtk::STYLE_PROVIDER_PRIORITY_APPLICATION)
          @black_css_provider = css
        end
      elsif @black_css_provider
        Gtk::StyleContext.remove_provider_for_display(display, @black_css_provider)
        @black_css_provider = nil
      end

      # Handle OLED high contrast
      if dark && theme_oled && high_contrast
        unless @black_hc_css_provider
          css = Gtk::CssProvider.new
          css.load_from_data(oled_hc_css)
          Gtk::StyleContext.add_provider_for_display(display, css, Gtk::STYLE_PROVIDER_PRIORITY_APPLICATION)
          @black_hc_css_provider = css
        end
      elsif @black_hc_css_provider
        Gtk::StyleContext.remove_provider_for_display(display, @black_hc_css_provider)
        @black_hc_css_provider = nil
      end
    end

    def oled_css
      <<~CSS
        window, .background {
          background-color: #000000;
        }

        textview text {
          background-color: #000000;
        }

        .sidebar-pane {
          background-color: #0a0a0a;
        }
      CSS
    end

    def oled_hc_css
      <<~CSS
        window, .background {
          color: #ffffff;
        }
      CSS
    end

    # Action handlers
    def on_new_note
      activate
      if window_model&.notebook
        name = window_model.generate_new_note_name
        @main_window.try_create_note(name)
      else
        toast(Strings::CREATE_NOTEBOOK_BEFORE_CREATING_NOTE)
      end
    end

    def on_edit_note
      if window_model&.note
        @main_window.request_edit_note(window_model.note)
      else
        toast(Strings::SELECT_NOTE_TO_EDIT)
      end
    end

    def on_delete_note
      if window_model&.note
        @main_window.request_delete_note(window_model.note)
      else
        toast(Strings::SELECT_NOTE_TO_DELETE)
      end
    end

    def on_export_note
      return unless window_model&.note

      dialog = Gtk::FileDialog.new
      dialog.title = Strings::EXPORT_NOTE

      dialog.save(active_window, nil) do |_dialog, result|
        begin
          file = dialog.save_finish(result)
          if file && window_model&.note
            FileUtils.save_to(file, window_model.current_buffer.get_all_text)
            toast(format(Strings::SAVED_X_TO_X, window_model.note.name, file.path))
          end
        rescue StandardError
          # Dialog cancelled
        end
      end
    end

    def on_new_notebook
      activate
      @main_window.request_new_notebook
    end

    def on_edit_notebook
      return unless window_model&.notebook

      @main_window.request_edit_notebook(window_model.notebook)
    end

    def on_delete_notebook
      return unless window_model&.notebook

      @main_window.request_delete_notebook(window_model.notebook)
    end

    def on_markdown_cheatsheet
      cheatsheet = UI::MarkdownCheatsheet.new(self)
      cheatsheet.present(active_window)
    end

    def on_empty_trash
      @main_window.request_empty_trash
    end

    def on_about
      about = Adw::AboutDialog.new
      about.application_icon = APP_ID
      about.application_name = 'Folio'
      about.developers = ['Greg Ross <greg@toolstack.com>', 'Zagura']
      about.issue_url = 'https://github.com/toolstack/Folio/issues'
      about.license_type = Gtk::License::GPL_3_0
      about.version = VERSION
      about.website = 'https://github.com/toolstack/Folio'
      about.comments = 'A beautiful markdown note-taking app for GNOME'
      about.present(active_window)
    end

    def on_preferences
      activate
      prefs = UI::PreferencesWindow.new(self, active_window)
      prefs.present(active_window)
    end

    def on_quit
      active_window&.close
      quit
    end
  end
end
