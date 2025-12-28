# frozen_string_literal: true

module Folio
  # Represents a single note (markdown or text file)
  class Note
    attr_reader :name, :extension, :notebook, :time_modified

    def initialize(name:, extension:, notebook:, time_modified:)
      @name = name
      @extension = extension
      @notebook = notebook
      @time_modified = time_modified
    end

    def file_name
      "#{@name}.#{@extension}"
    end

    def markdown?
      @extension.downcase == 'md'
    end

    def text?
      @extension.downcase == 'txt'
    end

    def path
      "#{@notebook.path}/#{file_name}"
    end

    def id
      "#{@notebook.name}/#{@name}"
    end

    def change(name:, extension:, notebook:, time_modified:)
      @name = name
      @extension = extension
      @notebook = notebook
      @time_modified = time_modified
    end

    def load_text
      file = Gio::File.new_for_path(path)

      unless file.query_exists
        file.create(Gio::FileCreateFlags::REPLACE_DESTINATION, nil)
        update_note_time
        return ''
      end

      success, contents, _etag = file.load_contents(nil)
      update_note_time

      success ? contents.pack('C*') : ''
    rescue StandardError => e
      warn "Error loading note: #{e.message}"
      ''
    end

    def validate_save
      file = Gio::File.new_for_path(path)

      begin
        file_info = file.query_info('time::modified', Gio::FileQueryInfoFlags::NONE, nil)
        file_time = file_info.modification_date_time
      rescue StandardError
        return true
      end

      file_time.to_unix == @time_modified.to_unix
    end

    def update_note_time
      file = Gio::File.new_for_path(path)

      begin
        file_info = file.query_info('time::modified', Gio::FileQueryInfoFlags::NONE, nil)
        file_time = file_info.modification_date_time
        @time_modified = file_time if file_time
      rescue StandardError
        # Keep existing time if we can't read it
      end

      @time_modified
    end

    def save(text)
      file = Gio::File.new_for_path(path)
      FileUtils.save_to(file, text)
      update_note_time
    end

    def ==(other)
      other.is_a?(Note) && @name == other.name && @notebook == other.notebook
    end

    alias eql? ==

    def hash
      [@name, @notebook&.name].hash
    end
  end
end
