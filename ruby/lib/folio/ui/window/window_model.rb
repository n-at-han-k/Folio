# frozen_string_literal: true

module Folio
  module UI
    # Central state management for the application window
    class WindowModel
      module State
        NOTEBOOK = 0
        NO_NOTEBOOK = 1
        ALL = 2
        TRASH = 3
      end

      attr_reader :notebook_provider, :note_container, :note, :state, :current_buffer
      attr_reader :notes_model, :notebooks_model, :search_sorter
      attr_accessor :is_unsaved

      # Callbacks
      attr_accessor :on_state_changed, :on_note_changed, :on_present_dialog, :on_navigate_to_notes

      def initialize
        @is_unsaved = false
        @note = nil
        @note_container = nil
        @state = State::NO_NOTEBOOK
        @current_buffer = nil
        @notes_model = nil
        @notebooks_model = nil
        @search_sorter = FuzzyStringSorter.new
        @window = nil
        @file_monitor = nil

        setup_provider
        setup_notebooks_model
        restore_last_note
      end

      def set_notebook(notebook)
        update_state(notebook ? State::NOTEBOOK : State::NO_NOTEBOOK, notebook)
      end

      def set_trash(trash)
        update_state(State::TRASH, trash)
      end

      def set_all
        all_notes = SimpleNoteContainer.new(Strings::ALL_NOTES) do
          @notebook_provider.get_all_notes
        end
        update_state(State::ALL, all_notes)
      end

      def notebook
        @note_container.is_a?(LocalNotebook) ? @note_container : nil
      end

      def save_note(window = nil)
        @window = window if window

        return unless @note && @is_unsaved

        unless @note.validate_save
          # File changed on disk - show dialog
          @on_present_dialog&.call(create_file_changed_dialog)
          return
        end

        @note.save(@current_buffer.get_all_text)
        @is_unsaved = false
      end

      def update_note(note, window = nil)
        @window = window if window

        return @current_buffer if @note == note

        save_note(window)

        @note = note
        @is_unsaved = false

        if note
          @current_buffer = MarkdownBuffer.new(note.load_text)
          setup_file_monitor(note)
          Folio.window_state_settings.set_string('note', note.id)
        else
          @current_buffer = nil
          @file_monitor&.cancel
          @file_monitor = nil
        end

        @on_note_changed&.call(note)
        @current_buffer
      end

      def select_note_at(index)
        return unless @notes_model

        if index == -1 || index >= @note_container.get_n_items
          update_note(nil)
        else
          note = @note_container.get_item(index)
          update_note(note)
        end
      end

      def select_notebook_at(index)
        return unless @notebooks_model

        if index == -1 || index >= @notebook_provider.notebooks.size
          set_notebook(nil)
        else
          notebook = @notebook_provider.notebooks[index]
          set_notebook(notebook)
        end
      end

      def select_notebook(notebook)
        return select_notebook_at(-1) unless notebook

        index = @notebook_provider.notebooks.index(notebook)
        select_notebook_at(index) if index
      end

      def select_note(note)
        return select_note_at(-1) unless note
        return unless @note_container

        @note_container.load
        index = @note_container.loaded_notes&.index(note)
        select_note_at(index) if index
      end

      def open_note_in_notebook(note)
        return unless note&.notebook

        select_notebook(note.notebook)
        select_note(note)
      end

      def create_notebook(info)
        notebook = @notebook_provider.new_notebook(info)
        update_notebooks
        select_notebook(notebook)
        notebook
      end

      def create_note(name)
        raise ProviderError::CouldntCreateFile, 'No notebook selected' unless notebook

        note = notebook.new_note(name)
        update_note(note)
        note
      end

      def change_notebook(notebook, info)
        @notebook_provider.change_notebook(notebook, info)
        set_notebook(notebook) if @note_container == notebook
        update_notebooks
      end

      def change_note(note, name, extension = nil, do_update = true)
        extension ||= note.extension
        note.notebook.change_note(note, name, extension)
        update_note(note) if do_update
      end

      def delete_notebook(notebook)
        set_notebook(nil)
        @notebook_provider.delete_notebook(notebook)
        update_notebooks
      end

      def restore_note(note)
        @notebook_provider.trash.restore_note(note)
      end

      def move_note(note, dest_notebook)
        return false unless note.notebook

        source_path = note.path
        dest_path = "#{dest_notebook.path}/#{note.file_name}"

        source_file = Gio::File.new_for_path(source_path)
        dest_file = Gio::File.new_for_path(dest_path)

        return false if dest_file.query_exists

        begin
          source_file.move(dest_file, Gio::FileCopyFlags::NONE, nil, nil)
        rescue StandardError
          return false
        end

        note.notebook.loaded_notes&.delete(note)
        set_notebook(nil)
        update_note(nil)
        select_notebook(dest_notebook)
        true
      end

      def empty_trash
        @notebook_provider.trash.delete_all
      rescue StandardError => e
        warn "Error emptying trash: #{e.message}"
      end

      def try_get_note_from_path(path)
        return nil if path.nil? || path.empty?

        parts = path.split('/')
        return nil if parts.length != 2

        notebook_name, note_name = parts

        notebook = @notebook_provider.notebooks.find { |nb| nb.name == notebook_name }
        return nil unless notebook

        notebook.load
        notebook.loaded_notes&.find { |n| n.name == note_name }
      end

      def generate_new_note_name(i = 0, full_name = nil)
        return Strings::NEW_NOTE_NAME unless notebook

        name = if full_name && !full_name.empty?
                 i.zero? ? full_name : "#{full_name} #{i}"
               else
                 i.zero? ? Strings::NEW_NOTE_NAME : format(Strings::NEW_NOTE_NAME_X, i)
               end

        notebook.loaded_notes&.each do |note|
          return generate_new_note_name(i + 1, full_name) if note.name == name
        end

        name
      end

      def search(query)
        @search_sorter.target = query
      end

      def update_notebooks
        setup_notebooks_model
      end

      private

      def setup_provider
        notes_dir = Folio.settings.get_string('notes-dir')
        notes_dir = FileUtils.expand_home_directory(notes_dir)

        @notebook_provider = Provider.new(Strings::TRASH)
        @notebook_provider.set_directory(notes_dir)
        @notebook_provider.load
      rescue StandardError => e
        warn "Error setting up provider: #{e.message}"
        @notebook_provider = Provider.new(Strings::TRASH)
      end

      def setup_notebooks_model
        # Create a simple list for notebooks
        @notebooks_model = @notebook_provider.notebooks
      end

      def restore_last_note
        note_path = Folio.window_state_settings.get_string('note')
        note = try_get_note_from_path(note_path)
        open_note_in_notebook(note) if note
      end

      def update_state(state, container = nil)
        is_different = @note_container != container
        last_container = @note_container

        update_note(nil) if is_different

        @note_container = container
        @state = state

        if container
          container.load
          @notes_model = container.loaded_notes
        else
          @notes_model = nil
        end

        @on_state_changed&.call(state, container)

        last_container&.unload if last_container && last_container != container && state != State::ALL
      end

      def setup_file_monitor(note)
        @file_monitor&.cancel

        file = Gio::File.new_for_path(note.path)
        @file_monitor = file.monitor_file(Gio::FileMonitorFlags::WATCH_HARD_LINKS, nil)
        @file_monitor.signal_connect('changed') do |_monitor, file, _other, event|
          on_file_changed(event, file)
        end
      rescue StandardError => e
        warn "Error setting up file monitor: #{e.message}"
      end

      def on_file_changed(event, _file)
        return unless event == Gio::FileMonitorEvent::CHANGES_DONE_HINT
        return unless @note

        @note.update_note_time

        if @is_unsaved
          @on_present_dialog&.call(create_file_changed_dialog)
        else
          @current_buffer = MarkdownBuffer.new(@note.load_text)
          @on_note_changed&.call(@note)
        end
      end

      def create_file_changed_dialog
        dialog = Adw::AlertDialog.new(
          Strings::FILE_CHANGED_ON_DISK,
          Strings::FILE_CHANGED_DIALOG_DOUBLE
        )

        dialog.add_response('reload', Strings::FILE_CHANGED_RELOAD)
        dialog.add_response('overwrite', Strings::FILE_CHANGED_OVERWRITE)
        dialog.close_response = 'overwrite'
        dialog.default_response = 'overwrite'

        dialog.signal_connect('response') do |_dialog, response|
          case response
          when 'reload'
            @current_buffer = MarkdownBuffer.new(@note.load_text)
            @is_unsaved = false
            @on_note_changed&.call(@note)
          else
            @note.save(@current_buffer.get_all_text)
            @is_unsaved = false
          end
        end

        dialog
      end
    end
  end
end
