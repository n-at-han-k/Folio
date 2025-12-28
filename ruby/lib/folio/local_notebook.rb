# frozen_string_literal: true

module Folio
  # A notebook stored on the local filesystem
  class LocalNotebook
    include Notebook

    attr_reader :info, :loaded_notes, :provider

    def initialize(provider, info)
      @provider = provider
      @info = info
      @loaded_notes = nil
      @disable_hidden_trash = Folio.settings.get_boolean('disable-hidden-trash')
      @note_sort_order = Folio.settings.get_int('note-sort-order')
    end

    def name
      @info.name
    end

    def path
      "#{@provider.notes_dir}/#{name}"
    end

    def load
      return if @loaded_notes

      @loaded_notes = []
      dir = Gio::File.new_for_path(path)

      begin
        enumerator = dir.enumerate_children(
          'standard::name,standard::display-name,standard::content-type,time::modified',
          Gio::FileQueryInfoFlags::NONE,
          nil
        )

        while (file_info = enumerator.next_file(nil))
          content_type = file_info.content_type
          next unless content_type&.start_with?('text') || content_type&.start_with?('application')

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
            notebook: self,
            time_modified: mod_time
          )
        end
      rescue StandardError => e
        warn "Notebook loading failed: #{e.message}"
      end

      sort_notes(@note_sort_order)
    end

    def unload
      @loaded_notes = nil
    end

    def sort_notes(order)
      @note_sort_order = order
      return unless @loaded_notes

      @loaded_notes.sort! do |a, b|
        case order
        when 1 # Time ascending
          a.time_modified.to_unix <=> b.time_modified.to_unix
        when 2 # Alpha ascending
          a.name.downcase <=> b.name.downcase
        when 3 # Alpha descending
          b.name.downcase <=> a.name.downcase
        when 4 # Natural ascending
          NaturalCollate.compare(a.name, b.name)
        when 5 # Natural descending
          NaturalCollate.compare(b.name, a.name)
        else # Default: Time descending
          b.time_modified.to_unix <=> a.time_modified.to_unix
        end
      end
    end

    def change(provider, info)
      @provider = provider
      @info = info
    end

    def new_note(name, extension = 'md')
      load

      file_name = "#{name}.#{extension}"
      note_path = "#{path}/#{file_name}"
      file = Gio::File.new_for_path(note_path)

      if file.query_exists
        raise ProviderError::AlreadyExists, "Note \"#{name}\" already exists in #{self.name}"
      end

      begin
        file.create(Gio::FileCreateFlags::NONE, nil)
      rescue StandardError => e
        raise ProviderError::CouldntCreateFile, "Couldn't create note at \"#{note_path}\": #{e.message}"
      end

      note = Note.new(
        name: name,
        extension: extension,
        notebook: self,
        time_modified: GLib::DateTime.new_now_local
      )

      @loaded_notes.unshift(note)
      note
    end

    def change_note(note, name, extension = nil)
      load
      extension ||= note.extension

      return if note.name == name && note.extension == extension

      original_path = note.path
      original_file = Gio::File.new_for_path(original_path)

      file_name = "#{name}.#{extension}"
      new_path = "#{path}/#{file_name}"
      new_file = Gio::File.new_for_path(new_path)

      if new_file.query_exists
        raise ProviderError::AlreadyExists, "Note at #{new_path} already exists"
      end

      begin
        original_file.set_display_name(file_name, nil)
      rescue StandardError => e
        raise ProviderError::CouldntCreateFile, "Couldn't change #{original_path} to #{new_path}: #{e.message}"
      end

      note.change(
        name: name,
        extension: extension,
        notebook: self,
        time_modified: GLib::DateTime.new_now_local
      )
    end

    def delete_note(note)
      load

      note_path = note.path
      file = Gio::File.new_for_path(note_path)

      unless file.query_exists
        raise ProviderError::CouldntDelete, "Couldn't delete note at #{note_path}"
      end

      trashed_dir_path = if @disable_hidden_trash
                           "#{@provider.trash_dir}/Trash/#{note.notebook.name}"
                         else
                           "#{@provider.trash_dir}/.trash/#{note.notebook.name}"
                         end

      trashed_path = "#{trashed_dir_path}/#{note.file_name}"

      begin
        trashed_dir = Gio::File.new_for_path(trashed_dir_path)
        trashed_dir.make_directory_with_parents(nil) unless trashed_dir.query_exists

        trashed_file = Gio::File.new_for_path(trashed_path)
        file.move(trashed_file, Gio::FileCopyFlags::OVERWRITE, nil, nil)
        @provider.trash.unload
      rescue StandardError => e
        raise ProviderError::CouldntDelete, "Couldn't move note from #{note_path} to #{trashed_path}: #{e.message}"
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

    def get_index_of(note)
      load
      return -1 unless note

      @loaded_notes.index(note) || -1
    end
  end
end
