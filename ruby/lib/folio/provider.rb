# frozen_string_literal: true

module Folio
  # Error types for provider operations
  module ProviderError
    class Base < StandardError; end
    class AlreadyExists < Base; end
    class CouldntCreateFile < Base; end
    class NotesHaventLoaded < Base; end
    class CouldntDelete < Base; end
    class CouldntMove < Base; end
  end

  # Manages notebooks and provides access to notes
  class Provider
    attr_reader :notebooks, :trash, :notes_dir, :trash_dir

    def initialize(trash_name = nil)
      @notebooks = []
      @disable_hidden_trash = Folio.settings.get_boolean('disable-hidden-trash')
      @trash_dir = Folio.settings.get_string('trash-dir')
      @notebook_sort_order = Folio.settings.get_int('notebook-sort-order')
      @trash = Trash.new(self, trash_name || '')
      @default_color = Gdk::RGBA.new.tap { |c| c.parse('#2ec27eff') }
    end

    def get_all_notes
      notes = []
      @notebooks.each do |notebook|
        notebook.load
        notes.concat(notebook.loaded_notes)
      end
      notes
    end

    def set_directory(notes_dir)
      @notes_dir = notes_dir
      file = Gio::File.new_for_path(notes_dir)

      if file.query_exists
        file_type = file.query_file_type(Gio::FileQueryInfoFlags::NONE, nil)
        unless file_type == Gio::FileType::DIRECTORY
          raise ProviderError::CouldntCreateFile, "File #{file.path} isn't a directory"
        end
      else
        begin
          file.make_directory_with_parents(nil)
        rescue StandardError => e
          raise ProviderError::CouldntCreateFile, "File #{file.path} couldn't be created: #{e.message}"
        end
      end

      update_data
    end

    def new_notebook(info)
      path = "#{@notes_dir}/#{info.name}"
      file = Gio::File.new_for_path(path)

      if file.query_exists
        raise ProviderError::AlreadyExists, "Notebook at #{path} already exists"
      end

      begin
        file.make_directory_with_parents(nil)
      rescue StandardError => e
        raise ProviderError::CouldntCreateFile, "Couldn't create file at #{path}: #{e.message}"
      end

      write_notebook_info(path, info)
      notebook = LocalNotebook.new(self, info)
      @notebooks << notebook
      notebook
    end

    def change_notebook(notebook, info)
      path = "#{@notes_dir}/#{info.name}"

      if notebook.name != info.name
        original_path = notebook.path
        original_file = Gio::File.new_for_path(original_path)
        file = Gio::File.new_for_path(path)

        if file.query_exists
          raise ProviderError::AlreadyExists, "Notebook at #{path} already exists"
        end

        begin
          original_file.set_display_name(info.name, nil)
        rescue StandardError => e
          raise ProviderError::CouldntCreateFile,
                "Couldn't change #{original_path} to #{path}: #{e.message}"
        end
      end

      write_notebook_info(path, info)
      notebook.change(self, info)
    end

    def delete_notebook(notebook)
      path = notebook.path

      file = Gio::File.new_for_path(path)
      unless file.query_exists
        raise ProviderError::CouldntDelete, "Notebook at '#{path}' doesn't exist"
      end

      trashed_nb_path = if @disable_hidden_trash
                          "#{@trash_dir}/Trash/#{notebook.name}"
                        else
                          "#{@trash_dir}/.trash/#{notebook.name}"
                        end

      trash_dir_file = Gio::File.new_for_path(trashed_nb_path)

      unless trash_dir_file.query_exists
        begin
          trash_dir_file.make_directory_with_parents(nil)
        rescue StandardError
          raise ProviderError::CouldntCreateFile, "Couldn't create trash folder at '#{trashed_nb_path}'"
        end
      end

      begin
        enumerator = file.enumerate_children(
          'standard::name,standard::display-name',
          Gio::FileQueryInfoFlags::NONE,
          nil
        )

        while (file_info = enumerator.next_file(nil))
          name = file_info.display_name
          orig_file = enumerator.child(file_info)
          trashed_file = Gio::File.new_for_path("#{trashed_nb_path}/#{name}")

          if orig_file.query_file_type(Gio::FileQueryInfoFlags::NOFOLLOW_SYMLINKS) == Gio::FileType::DIRECTORY &&
             trashed_file.query_exists
            FileUtils.recursive_delete(trashed_file)
          end

          orig_file.move(trashed_file, Gio::FileCopyFlags::OVERWRITE, nil, nil)
        end
      rescue StandardError
        raise ProviderError::CouldntDelete, "Couldn't move notebook from #{path} to #{trashed_nb_path}"
      end

      @trash.unload

      begin
        file.delete(nil)
      rescue StandardError => e
        raise ProviderError::CouldntDelete, "Couldn't delete notebook at #{path}: #{e.message}"
      end

      @notebooks.delete(notebook)
    end

    def load
      @notebooks = list_directory(@notes_dir)
      sort_notebooks(@notebook_sort_order)
    end

    def unload
      @notebooks = []
    end

    def sort_notebooks(order)
      @notebook_sort_order = order

      @notebooks.sort! do |a, b|
        case order
        when 1 # Time ascending
          a.info.time_modified.to_unix <=> b.info.time_modified.to_unix
        when 2 # Alpha ascending
          a.name.downcase <=> b.name.downcase
        when 3 # Alpha descending
          b.name.downcase <=> a.name.downcase
        when 4 # Natural ascending
          NaturalCollate.compare(a.name, b.name)
        when 5 # Natural descending
          NaturalCollate.compare(b.name, a.name)
        else # Default: Time descending
          b.info.time_modified.to_unix <=> a.info.time_modified.to_unix
        end
      end

      @notebooks
    end

    def get_n_items
      @notebooks.size
    end

    def get_item(index)
      @notebooks[index]
    end

    private

    def list_directory(notes_dir)
      notebooks = []
      dir = Gio::File.new_for_path(notes_dir)

      begin
        enumerator = dir.enumerate_children(
          'standard::name,standard::type,standard::display-name,time::modified',
          Gio::FileQueryInfoFlags::NONE,
          nil
        )

        while (file_info = enumerator.next_file(nil))
          next unless file_info.file_type == Gio::FileType::DIRECTORY

          name = file_info.display_name
          time = file_info.modification_date_time

          next if @disable_hidden_trash && name == 'Trash'
          next if name.start_with?('.')
          next if ['.trash', 'Trash'].include?(name)

          path = "#{notes_dir}/#{name}"
          notebooks << LocalNotebook.new(self, read_notebook_info(name, time, path))
        end
      rescue StandardError => e
        warn "Error listing directory: #{e.message}"
      end

      notebooks
    end

    def update_data
      version_file = Gio::File.new_for_path("#{@notes_dir}/.version")

      if version_file.query_exists
        begin
          success, contents, _etag = version_file.load_contents(nil)
          if success
            last_version = contents.pack('C*')
            return if last_version == VERSION
          end
          version_file.delete(nil)
        rescue StandardError
          # Continue with update
        end
      end

      begin
        stream = version_file.create(Gio::FileCreateFlags::REPLACE_DESTINATION, nil)
        stream.write(VERSION.bytes, nil)
        stream.close(nil)
      rescue StandardError => e
        warn "Error writing version file: #{e.message}"
      end
    end

    def write_notebook_info(notebook_path, info)
      write_data_file(notebook_path, 'color', info.color.to_s)
      write_data_file(notebook_path, 'icon_type', NotebookIconType.to_s(info.icon_type))
      write_data_file(notebook_path, 'icon_name', info.icon_name)
      write_data_file(notebook_path, 'custom_icon_label', info.custom_icon_label)
    rescue StandardError => e
      warn "Error writing notebook info: #{e.message}"
    end

    def read_notebook_info(name, time_modified, notebook_path)
      NotebookInfo.new(
        name: name,
        color: read_color(notebook_path),
        icon_type: read_icon_type(notebook_path),
        icon_name: read_data_file(notebook_path, 'icon_name'),
        time_modified: time_modified,
        custom_icon_label: read_data_file(notebook_path, 'custom_icon_label')
      )
    end

    def read_color(notebook_path)
      data = read_data_file(notebook_path, 'color')
      return @default_color unless data

      rgba = Gdk::RGBA.new
      return @default_color unless rgba.parse(data.strip)

      rgba
    end

    def read_icon_type(notebook_path)
      data = read_data_file(notebook_path, 'icon_type')
      return NotebookIconType::DEFAULT unless data

      NotebookIconType.from_string(data.strip)
    end

    def write_data_file(notebook_path, data_name, data)
      path = "#{notebook_path}/.config/#{data_name}"
      file = Gio::File.new_for_path(path)

      file.delete(nil) if file.query_exists
      return unless data

      parent = file.parent
      parent.make_directory_with_parents(nil) unless parent.query_exists

      stream = file.create(Gio::FileCreateFlags::REPLACE_DESTINATION, nil)
      stream.write(data.bytes, nil)
      stream.close(nil)
    rescue StandardError => e
      warn "Error writing data file #{data_name}: #{e.message}"
    end

    def read_data_file(notebook_path, data_name)
      path = "#{notebook_path}/.config/#{data_name}"
      file = Gio::File.new_for_path(path)

      return nil unless file.query_exists

      success, contents, _etag = file.load_contents(nil)
      success ? contents.pack('C*') : nil
    rescue StandardError
      nil
    end
  end
end
