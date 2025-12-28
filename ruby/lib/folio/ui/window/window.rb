# frozen_string_literal: true

module Folio
  module UI
    # Main application window
    class Window < Adw::ApplicationWindow
      attr_reader :window_model, :edit_view

      def initialize(app)
        super(application: app, title: 'Folio')

        @app = app
        @window_model = WindowModel.new

        set_default_size(
          Folio.window_state_settings.get_int('width'),
          Folio.window_state_settings.get_int('height')
        )
        self.maximized = Folio.window_state_settings.get_boolean('maximized')

        setup_actions
        setup_ui
        setup_signals
        setup_settings_bindings

        update_state(@window_model.state, @window_model.note_container)
        update_note(@window_model.note)
      end

      def toast(message)
        toast_obj = Adw::Toast.new(message)
        @toast_overlay.add_toast(toast_obj)
      end

      def navigate_to_notes
        @leaflet.show_content = false
      end

      def navigate_to_edit_view
        @leaflet.show_content = true
      end

      def search_notes(query)
        @notes_search_bar.search_mode_enabled = true
        @notes_search_entry.text = query
      end

      def resize_toolbar
        @edit_view.resize_toolbar
      end

      def request_new_notebook
        popup = NotebookCreatePopup.new(self)
        popup.title = Strings::NEW_NOTEBOOK
        popup.present(self)
      end

      def request_edit_notebook(notebook)
        popup = NotebookCreatePopup.new(self, notebook)
        popup.title = Strings::EDIT_NOTEBOOK
        popup.present(self)
      end

      def request_delete_notebook(notebook)
        show_confirmation_popup(
          Strings::DELETE_NOTEBOOK,
          format(Strings::DELETE_NOTEBOOK_CONFIRMATION, notebook.name)
        ) do
          try_delete_notebook(notebook)
        end
      end

      def request_edit_note(note)
        popup = NoteCreatePopup.new(self, note)
        popup.title = Strings::RENAME_NOTE
        popup.present(self)
      end

      def request_delete_note(note, is_trash: false)
        show_confirmation_popup(
          Strings::DELETE_NOTE,
          format(Strings::DELETE_NOTE_CONFIRMATION, note.name)
        ) do
          try_delete_note(note, is_trash: is_trash)
        end
      end

      def request_empty_trash
        show_confirmation_popup(
          Strings::EMPTY_TRASH,
          Strings::EMPTY_TRASH_CONFIRMATION
        ) do
          @window_model.update_note(nil, self)
          @window_model.empty_trash
        end
      end

      def try_create_note(name)
        if name.include?('/')
          toast(Strings::NOTE_NAME_SHOULDNT_CONTAIN_RESERVED_CHAR)
          return
        end

        if name.strip.empty?
          toast(Strings::NOTE_NAME_SHOULDNT_BE_BLANK)
          return
        end

        @window_model.create_note(name)
      rescue ProviderError::AlreadyExists
        toast(format(Strings::NOTE_X_ALREADY_EXISTS, name))
      rescue ProviderError::CouldntCreateFile
        toast(Strings::COULDNT_CREATE_NOTE)
      rescue StandardError
        toast(Strings::UNKNOWN_ERROR)
      end

      def try_rename_note(note, file_name)
        dot_i = file_name.rindex('.')
        extension = dot_i ? file_name[(dot_i + 1)..] : 'md'
        name = dot_i ? file_name[0...dot_i] : file_name

        if name.include?('/')
          toast(Strings::NOTE_NAME_SHOULDNT_CONTAIN_RESERVED_CHAR)
          return false
        end

        if name.strip.empty?
          toast(Strings::NOTE_NAME_SHOULDNT_BE_BLANK)
          return false
        end

        save_current_note if @window_model.note == note
        @window_model.change_note(note, name, extension, @window_model.note == note)
        true
      rescue ProviderError::AlreadyExists
        toast(format(Strings::NOTE_X_ALREADY_EXISTS, name))
        false
      rescue ProviderError::CouldntCreateFile
        toast(Strings::COULDNT_CHANGE_NOTE)
        false
      rescue StandardError
        toast(Strings::UNKNOWN_ERROR)
        false
      end

      def try_delete_note(note, is_trash: false)
        @window_model.update_note(nil, self)
        note.notebook.delete_note(note)
        toast(format(Strings::NOTE_TRASHED, note.name)) unless is_trash
      rescue ProviderError::CouldntDelete
        toast(Strings::COULDNT_DELETE_NOTE)
      rescue StandardError
        toast(Strings::UNKNOWN_ERROR)
      end

      def try_create_notebook(info)
        if info.name.include?('/')
          toast(Strings::NOTEBOOK_NAME_SHOULDNT_CONTAIN_RESERVED_CHAR)
          return
        end

        if info.name.strip.empty?
          toast(Strings::NOTEBOOK_NAME_SHOULDNT_BE_BLANK)
          return
        end

        @window_model.create_notebook(info)
        @notebooks_bar.update_notebooks
      rescue ProviderError::AlreadyExists
        toast(format(Strings::NOTEBOOK_X_ALREADY_EXISTS, info.name))
      rescue ProviderError::CouldntCreateFile
        toast(Strings::COULDNT_CREATE_NOTEBOOK)
      rescue StandardError
        toast(Strings::UNKNOWN_ERROR)
      end

      def try_change_notebook(notebook, info)
        if info.name.include?('/')
          toast(Strings::NOTEBOOK_NAME_SHOULDNT_CONTAIN_RESERVED_CHAR)
          return
        end

        if info.name.strip.empty?
          toast(Strings::NOTEBOOK_NAME_SHOULDNT_BE_BLANK)
          return
        end

        @window_model.change_notebook(notebook, info)
        @notebooks_bar.update_notebooks
      rescue ProviderError::AlreadyExists
        toast(format(Strings::NOTEBOOK_X_ALREADY_EXISTS, info.name))
      rescue ProviderError::CouldntCreateFile
        toast(Strings::COULDNT_CHANGE_NOTEBOOK)
      rescue StandardError
        toast(Strings::UNKNOWN_ERROR)
      end

      def try_delete_notebook(notebook)
        @window_model.delete_notebook(notebook)
        @notebooks_bar.update_notebooks
      rescue ProviderError::CouldntDelete
        toast(Strings::COULDNT_DELETE_NOTEBOOK)
      rescue StandardError
        toast(Strings::UNKNOWN_ERROR)
      end

      def save_current_note
        @window_model.save_note(self)
      end

      private

      def setup_actions
        actions = {
          'format-bold' => -> { @edit_view.format_selection_bold },
          'format-italic' => -> { @edit_view.format_selection_italic },
          'format-strikethrough' => -> { @edit_view.format_selection_strikethrough },
          'format-highlight' => -> { @edit_view.format_selection_highlight },
          'insert-link' => -> { @edit_view.insert_link },
          'insert-code-span' => -> { @edit_view.insert_code_span },
          'insert-horizontal-rule' => -> { @edit_view.insert_horizontal_rule },
          'toggle-sidebar' => -> { toggle_sidebar },
          'search-notes' => -> { toggle_search },
          'save-note' => -> { save_current_note },
          'toggle-fullscreen' => -> { self.fullscreened = !fullscreened? },
          'zoom-in' => -> { @edit_view.zoom_in },
          'zoom-out' => -> { @edit_view.zoom_out }
        }

        actions.each do |name, callback|
          action = Gio::SimpleAction.new(name, nil)
          action.signal_connect('activate') { callback.call }
          add_action(action)
        end
      end

      def setup_ui
        # Main layout
        @toast_overlay = Adw::ToastOverlay.new

        # Navigation split view (sidebar + content)
        @leaflet = Adw::NavigationSplitView.new

        # Sidebar
        sidebar_page = create_sidebar
        @leaflet.sidebar = sidebar_page

        # Content (edit view)
        content_page = create_content
        @leaflet.content = content_page

        @toast_overlay.child = @leaflet
        self.content = @toast_overlay
      end

      def create_sidebar
        sidebar = Adw::NavigationPage.new(Gtk::Box.new(:horizontal, 0), 'Sidebar')

        sidebar_box = Gtk::Box.new(:horizontal, 0)

        # Notebooks bar
        @notebooks_bar = NotebooksBar.new
        @notebooks_bar.width_request = 160
        sidebar_box.append(@notebooks_bar)

        # Notes list
        notes_box = Gtk::Box.new(:vertical, 0)
        notes_box.hexpand = true

        # Notes header
        notes_header = Adw::HeaderBar.new
        notes_header.show_end_title_buttons = false

        @notebook_title = Adw::WindowTitle.new('', '')
        notes_header.title_widget = @notebook_title

        # New note button
        @create_note_button = Gtk::Button.new
        @create_note_button.icon_name = 'list-add-symbolic'
        @create_note_button.tooltip_text = Strings::NEW_NOTE
        @create_note_button.action_name = 'app.new-note'
        notes_header.pack_start(@create_note_button)

        # Empty trash button
        @empty_trash_button = Gtk::Button.new
        @empty_trash_button.icon_name = 'user-trash-symbolic'
        @empty_trash_button.tooltip_text = Strings::EMPTY_TRASH
        @empty_trash_button.visible = false
        @empty_trash_button.signal_connect('clicked') { request_empty_trash }
        notes_header.pack_start(@empty_trash_button)

        notes_box.append(notes_header)

        # Search bar
        @notes_search_bar = Gtk::SearchBar.new
        @notes_search_entry = Gtk::SearchEntry.new
        @notes_search_entry.hexpand = true
        @notes_search_entry.signal_connect('search-changed') do
          @window_model.search(@notes_search_entry.text)
        end
        @notes_search_bar.child = @notes_search_entry
        @notes_search_bar.connect_entry(@notes_search_entry)
        notes_box.append(@notes_search_bar)

        # Notes list
        @notes_scrolled = Gtk::ScrolledWindow.new
        @notes_scrolled.hexpand = true
        @notes_scrolled.vexpand = true

        @notes_list = Gtk::Box.new(:vertical, 2)
        @notes_list.margin_top = 6
        @notes_list.margin_bottom = 6
        @notes_list.margin_start = 6
        @notes_list.margin_end = 6

        @notes_scrolled.child = @notes_list
        notes_box.append(@notes_scrolled)

        sidebar_box.append(notes_box)

        sidebar.child = sidebar_box
        sidebar
      end

      def create_content
        content_box = Gtk::Box.new(:vertical, 0)

        # Header bar
        @edit_header = Adw::HeaderBar.new
        @edit_header.show_start_title_buttons = false

        # Note title
        title_box = Gtk::Box.new(:vertical, 2)
        @note_title = Gtk::Label.new
        @note_title.add_css_class('title')
        title_box.append(@note_title)

        @note_subtitle = Gtk::Label.new
        @note_subtitle.add_css_class('subtitle')
        @note_subtitle.visible = false
        title_box.append(@note_subtitle)

        @edit_header.title_widget = title_box

        # Save indicator
        @save_indicator = Gtk::Label.new('●')
        @save_indicator.visible = false
        @save_indicator.add_css_class('dim-label')
        @edit_header.pack_start(@save_indicator)

        # Menu button
        @more_button = Gtk::MenuButton.new
        @more_button.icon_name = 'open-menu-symbolic'
        @more_button.visible = false

        menu = Gio::Menu.new
        menu.append('Export', 'app.export-note')
        menu.append('Zoom In', 'win.zoom-in')
        menu.append('Zoom Out', 'win.zoom-out')
        @more_button.menu_model = menu

        @edit_header.pack_end(@more_button)

        content_box.append(@edit_header)

        # Edit view
        @edit_view = EditView.new
        @edit_view.hexpand = true
        @edit_view.vexpand = true
        content_box.append(@edit_view)

        # Empty states
        @empty_notebook_box = create_empty_state('document-new-symbolic', 'Create a note to get started')
        @empty_trash_box = create_empty_state('user-trash-symbolic', 'Trash is empty')
        @no_notebook_box = create_empty_state('folder-symbolic', 'Select or create a notebook')

        content_box.append(@empty_notebook_box)
        content_box.append(@empty_trash_box)
        content_box.append(@no_notebook_box)

        Adw::NavigationPage.new(content_box, 'Content')
      end

      def create_empty_state(icon_name, text)
        box = Gtk::Box.new(:vertical, 12)
        box.halign = Gtk::Align::CENTER
        box.valign = Gtk::Align::CENTER
        box.hexpand = true
        box.vexpand = true
        box.visible = false

        icon = Gtk::Image.new(icon_name: icon_name)
        icon.pixel_size = 64
        icon.add_css_class('dim-label')
        box.append(icon)

        label = Gtk::Label.new(text)
        label.add_css_class('dim-label')
        box.append(label)

        box
      end

      def setup_signals
        # Window model callbacks
        @window_model.on_state_changed = ->(state, container) { update_state(state, container) }
        @window_model.on_note_changed = ->(note) { update_note(note) }
        @window_model.on_present_dialog = ->(dialog) { dialog.present(self) }
        @window_model.on_navigate_to_notes = -> { navigate_to_notes }

        # Close request
        signal_connect('close-request') do
          save_current_note
          Folio.window_state_settings.set_int('width', default_width)
          Folio.window_state_settings.set_int('height', default_height)
          Folio.window_state_settings.set_boolean('maximized', maximized?)
          false
        end

        # Initialize notebooks bar
        @notebooks_bar.init(self)
      end

      def setup_settings_bindings
        # Dark mode
        @app.style_manager.signal_connect('notify::dark') do
          @edit_view.on_dark_changed(@app.style_manager.dark?)
        end
        @edit_view.on_dark_changed(@app.style_manager.dark?)
      end

      def update_state(state, container)
        @create_note_button.visible = state == WindowModel::State::NOTEBOOK
        @empty_trash_button.visible = state == WindowModel::State::TRASH

        if container
          @notebook_title.title = container.name

          if state == WindowModel::State::TRASH
            @notebook_title.subtitle = format(Strings::X_NOTES, container.get_n_items)
          else
            @notebook_title.subtitle = nil
          end

          # Update notes list
          update_notes_list(container)
          set_text_view_state(state == WindowModel::State::TRASH ? :empty_trash : :empty_notebook)
        else
          @notebook_title.title = nil
          @notebook_title.subtitle = nil
          set_text_view_state(:no_notebook)
        end

        recolor(container)
      end

      def update_note(note)
        if note
          @note_title.label = note.markdown? ? note.name : note.file_name
          @note_subtitle.label = note.notebook.name
          @note_subtitle.visible = true

          @edit_view.buffer = @window_model.current_buffer
          @edit_view.text_mode = !note.markdown?
          @edit_view.is_editable = @window_model.state == WindowModel::State::NOTEBOOK

          set_text_view_state(:text_view)
          @more_button.visible = @edit_view.is_editable
        else
          @note_title.label = nil
          @note_subtitle.visible = false
          @more_button.visible = false

          state = @window_model.state == WindowModel::State::TRASH ? :empty_trash : :empty_notebook
          set_text_view_state(state)
        end

        @save_indicator.visible = @window_model.is_unsaved
      end

      def update_notes_list(container)
        # Clear existing notes
        child = @notes_list.first_child
        while child
          next_child = child.next_sibling
          @notes_list.remove(child)
          child = next_child
        end

        return unless container

        container.load
        container.loaded_notes&.each do |note|
          card = NoteCard.new
          card.window = self
          card.note = note
          @notes_list.append(card)
        end
      end

      def set_text_view_state(state)
        @edit_view.visible = state == :text_view
        @empty_notebook_box.visible = state == :empty_notebook
        @empty_trash_box.visible = state == :empty_trash
        @no_notebook_box.visible = state == :no_notebook
      end

      def recolor(container)
        return unless container.respond_to?(:color) && container.color

        color = container.color
        rgb = Color.rgba_to_rgb(color)
        hsl = Color.rgb_to_hsl(rgb)

        hsl.l = 0.5
        rgba = Color.rgb_to_rgba(Color.hsl_to_rgb(hsl))

        @edit_view.theme_color = rgba
      end

      def toggle_sidebar
        @leaflet.collapsed = !@leaflet.collapsed
      end

      def toggle_search
        @notes_search_bar.search_mode_enabled = !@notes_search_bar.search_mode_enabled
      end

      def show_confirmation_popup(title, description, &callback)
        dialog = Adw::AlertDialog.new(title, description)

        dialog.close_response = 'cancel'
        dialog.add_response('cancel', Strings::CANCEL)
        dialog.add_response('do', title)
        dialog.set_response_appearance('do', Adw::ResponseAppearance::DESTRUCTIVE)

        dialog.signal_connect('response') do |_dialog, response|
          callback.call if response == 'do'
        end

        dialog.present(self)
      end
    end
  end
end
