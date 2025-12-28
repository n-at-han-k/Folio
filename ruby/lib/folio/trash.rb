# frozen_string_literal: true

module Folio
  # Manages deleted notes in the trash
  class Trash
    include NoteContainer

    attr_reader :name, :loaded_notes, :provider

    def initialize(provider, name = '')
      @provider = provider
      @name = name.empty? ? Strings::TRASH : name
      @loaded_notes = nil
      @disable_hidden_trash = Folio.settings.get_boolean('disable-hidden-trash')
    end

    def path
      if @disable_hidden_trash
        "#{@provider.trash_dir}/Trash"
      else
        "#{@provider.trash_dir}/.trash"
      end
    end

    def load
      return if @loaded_notes

      @loaded_notes = []
      dir = Gio::File.new_for_path(path)

      # Create trash directory if it doesn't exist
      unless dir.query_exists
        begin
          dir.make_directory_with_parents(nil)
        rescue StandardError => e
          warn "Trash directory couldn't be created: #{e.message}"
          return
        end
      end

      file_type = dir.query_file_type(Gio::FileQueryInfoFlags::NONE, nil)
      unless file_type == Gio::FileType::DIRECTORY
        warn "Trash path is not a directory: #{path}"
        return
      end

      begin
        enumerator = dir.enumerate_children(
          'standard::name,standard::display-name',
          Gio::FileQueryInfoFlags::NONE,
          nil
        )

        while (file_info = enumerator.next_file(nil))
          name = file_info.display_name
          next if name.start_with?('.')

          notebook = TrashedNotebook.new(self, NotebookInfo.new(name: name))
          load_notebook(notebook)
        end
      rescue StandardError => e
        warn "Trash loading failed: #{e.message}"
      end

      @loaded_notes.sort! { |a, b| b.time_modified.to_unix <=> a.time_modified.to_unix }
    end

    def unload
      @loaded_notes = nil
    end

    def delete_note(note)
      load

      note_path = note.path
      file = Gio::File.new_for_path(note_path)

      unless file.query_exists
        raise ProviderError::CouldntDelete, "Couldn't delete note at #{note_path}"
      end

      begin
        file.delete(nil)
      rescue StandardError => e
        raise ProviderError::CouldntDelete, "Couldn't delete note at #{note_path}: #{e.message}"
      end

      @loaded_notes.delete(note)
    end

    def delete_all
      load

      @loaded_notes.each do |note|
        file = Gio::File.new_for_path(note.path)
        next unless file.query_exists

        begin
          file.delete(nil)
        rescue StandardError => e
          raise ProviderError::CouldntDelete, "Couldn't delete note at #{note.path}: #{e.message}"
        end
      end

      @loaded_notes = []
    end

    def restore_note(note)
      load

      note_path = note.path
      file = Gio::File.new_for_path(note_path)

      unless file.query_exists
        raise ProviderError::CouldntMove, "Couldn't restore note at #{note_path}"
      end

      restore_dir_path = "#{@provider.notes_dir}/#{note.notebook.name}"
      restore_path = "#{restore_dir_path}/#{note.file_name}"
      restore_file = Gio::File.new_for_path(restore_path)

      if restore_file.query_exists
        raise ProviderError::AlreadyExists,
              "Couldn't move from #{note_path} to #{restore_path}, file already exists"
      end

      begin
        restore_dir = Gio::File.new_for_path(restore_dir_path)
        restore_dir.make_directory_with_parents(nil) unless restore_dir.query_exists

        file.move(restore_file, Gio::FileCopyFlags::NONE, nil, nil)
      rescue StandardError => e
        raise ProviderError::CouldntMove, "Couldn't restore note at #{note_path}: #{e.message}"
      end

      @loaded_notes.delete(note)
    end

    def get_n_items
      load
      @loaded_notes.size
    end

    def get_item(index)
      load
      @loaded_notes[index]
    end

    private

    def load_notebook(notebook)
      dir = Gio::File.new_for_path(notebook.path)

      begin
        enumerator = dir.enumerate_children(
          'standard::name,standard::display-name,standard::content-type,time::modified',
          Gio::FileQueryInfoFlags::NONE,
          nil
        )

        while (file_info = enumerator.next_file(nil))
          content_type = file_info.content_type
          next unless content_type&.start_with?('text') ||
                      content_type == 'application/x-zerosize'

          display_name = file_info.display_name
          next if display_name.start_with?('.')

          dot_i = display_name.rindex('.')
          next unless dot_i

          extension = display_name[(dot_i + 1)..]
          name = display_name[0...dot_i]
          mod_time = file_info.modification_date_time

          @loaded_notes << Note.new(
            name: name,
            extension: extension,
            notebook: notebook,
            time_modified: mod_time
          )
        end
      rescue StandardError => e
        warn "Error loading trashed notebook: #{e.message}"
      end
    end
  end
end
