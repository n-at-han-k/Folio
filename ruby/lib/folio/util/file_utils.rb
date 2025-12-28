# frozen_string_literal: true

module Folio
  module FileUtils
    class << self
      def save_to(file, text)
        if file.query_exists
          # Check if content changed
          begin
            success, contents, _etag = file.load_contents(nil)
            return if success && contents.pack('C*') == text
          rescue StandardError
            # Continue with save if we can't read
          end
        else
          # Ensure parent directory exists
          parent = file.parent
          parent.make_directory_with_parents(nil) unless parent.query_exists
        end

        file.replace_contents(text, nil, false, Gio::FileCreateFlags::NONE, nil)
      rescue StandardError => e
        warn "Error saving file: #{e.message}"
      end

      def recursive_delete(path)
        return unless path.query_exists

        if path.query_file_type(Gio::FileQueryInfoFlags::NOFOLLOW_SYMLINKS) == Gio::FileType::DIRECTORY
          enumerator = path.enumerate_children(
            'standard::name,standard::type',
            Gio::FileQueryInfoFlags::NOFOLLOW_SYMLINKS,
            nil
          )

          while (file_info = enumerator.next_file(nil))
            child = enumerator.child(file_info)
            if file_info.file_type == Gio::FileType::DIRECTORY
              recursive_delete(child)
            else
              child.delete(nil)
            end
          end
        end

        path.delete(nil)
      rescue StandardError => e
        warn "Error deleting: #{e.message}"
      end

      def expand_home_directory(path)
        return path unless path.start_with?('~')

        home = GLib.home_dir
        if path.length > 1 && path[1] != '/'
          "#{home}/#{path[1..]}"
        else
          "#{home}#{path[1..]}"
        end
      end
    end
  end
end
