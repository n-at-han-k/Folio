# frozen_string_literal: true

module Folio
  module UI
    # Dialog for creating or renaming a note
    class NoteCreatePopup < Adw::Dialog
      attr_accessor :title

      def initialize(window, note = nil)
        super()

        @window = window
        @note = note
        @is_edit = !note.nil?

        self.title = @is_edit ? Strings::RENAME_NOTE : Strings::NEW_NOTE
        self.content_width = 400

        setup_ui
      end

      private

      def setup_ui
        box = Gtk::Box.new(:vertical, 12)
        box.margin_top = 24
        box.margin_bottom = 24
        box.margin_start = 24
        box.margin_end = 24

        # Header
        header = Adw::HeaderBar.new
        header.show_end_title_buttons = false
        header.show_start_title_buttons = false

        title_label = Gtk::Label.new(@is_edit ? Strings::RENAME_NOTE : Strings::NEW_NOTE)
        title_label.add_css_class('title')
        header.title_widget = title_label

        cancel_button = Gtk::Button.new(label: Strings::CANCEL)
        cancel_button.signal_connect('clicked') { close }
        header.pack_start(cancel_button)

        apply_button = Gtk::Button.new(label: @is_edit ? Strings::APPLY : Strings::NEW_NOTE)
        apply_button.add_css_class('suggested-action')
        apply_button.signal_connect('clicked') { on_apply }
        header.pack_end(apply_button)

        box.append(header)

        # Name entry
        name_group = Adw::PreferencesGroup.new
        @name_row = Adw::EntryRow.new
        @name_row.title = 'Name'
        @name_row.text = @note ? @note.file_name : ''
        @name_row.signal_connect('entry-activated') { on_apply }
        name_group.add(@name_row)
        box.append(name_group)

        self.child = box
      end

      def on_apply
        name = @name_row.text

        if name.strip.empty?
          return
        end

        if @is_edit
          @window.try_rename_note(@note, name)
        else
          # Remove extension for new notes
          dot_i = name.rindex('.')
          name = name[0...dot_i] if dot_i
          @window.try_create_note(name)
        end

        close
      end
    end
  end
end
