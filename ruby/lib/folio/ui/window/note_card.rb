# frozen_string_literal: true

module Folio
  module UI
    # Card widget for displaying a note in the sidebar
    class NoteCard < Gtk::Box
      attr_accessor :note, :window

      def initialize
        super(orientation: :vertical, spacing: 4)

        @note = nil
        @window = nil

        add_css_class('note-card')
        margin_start = 6
        margin_end = 6
        margin_top = 4
        margin_bottom = 4

        setup_ui
      end

      def note=(value)
        @note = value
        update_display
      end

      private

      def setup_ui
        # Note name
        @name_label = Gtk::Label.new
        @name_label.xalign = 0
        @name_label.hexpand = true
        @name_label.add_css_class('heading')
        @name_label.ellipsize = Pango::EllipsizeMode::END
        append(@name_label)

        # Modification time
        @time_label = Gtk::Label.new
        @time_label.xalign = 0
        @time_label.add_css_class('dim-label')
        @time_label.add_css_class('caption')
        append(@time_label)

        # Click handler
        gesture = Gtk::GestureClick.new
        gesture.button = Gdk::BUTTON_PRIMARY
        gesture.signal_connect('released') do
          on_click
        end
        add_controller(gesture)

        # Right-click menu
        menu_gesture = Gtk::GestureClick.new
        menu_gesture.button = Gdk::BUTTON_SECONDARY
        menu_gesture.signal_connect('pressed') do |_gesture, _n, x, y|
          show_context_menu(x, y)
        end
        add_controller(menu_gesture)
      end

      def update_display
        return unless @note

        @name_label.label = @note.markdown? ? @note.name : @note.file_name

        # Format time
        time = @note.time_modified
        if time
          @time_label.label = format_time(time)
        else
          @time_label.label = ''
        end
      end

      def format_time(time)
        now = GLib::DateTime.new_now_local

        if time.year == now.year && time.day_of_year == now.day_of_year
          time.format('%H:%M')
        elsif time.year == now.year
          time.format('%b %d')
        else
          time.format('%Y-%m-%d')
        end
      end

      def on_click
        return unless @note && @window

        @window.window_model.update_note(@note, @window)
        @window.navigate_to_edit_view
      end

      def show_context_menu(x, y)
        return unless @note && @window

        menu = Gio::Menu.new

        if @window.window_model.state == WindowModel::State::TRASH
          menu.append('Restore', 'note.restore')
          menu.append('Delete Permanently', 'note.delete-permanently')
        else
          menu.append('Rename', 'app.edit-note')
          menu.append('Move to...', 'note.move')
          menu.append('Delete', 'app.delete-note')
        end

        popover = Gtk::PopoverMenu.new
        popover.menu_model = menu
        popover.set_parent(self)
        popover.pointing_to = Gdk::Rectangle.new(x.to_i, y.to_i, 1, 1)
        popover.popup
      end
    end
  end
end
