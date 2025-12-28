# frozen_string_literal: true

module Folio
  module UI
    # Main markdown editor view
    class EditView < Gtk::Box
      MIN_SCALE = 10
      MAX_SCALE = 600

      attr_accessor :toolbar_enabled, :is_editable, :scale, :text_mode
      attr_reader :toolbar, :scrolled_window

      def initialize
        super(orientation: :vertical, spacing: 0)

        @toolbar_enabled = true
        @is_editable = true
        @scale = 100
        @text_mode = false

        setup_ui
        setup_settings
        setup_signals
      end

      def buffer
        @markdown_view.buffer
      end

      def buffer=(value)
        @markdown_view.buffer = value
        return unless value

        start_iter = value.get_start_iter
        value.place_cursor(start_iter)
      end

      def theme_color
        @markdown_view.theme_color
      end

      def theme_color=(value)
        @markdown_view.theme_color = value
      end

      def text_mode=(value)
        @text_mode = value
        @markdown_view.text_mode = value
        update_toolbar_visibility
      end

      def zoom_in
        new_scale = @scale + 10
        self.scale = new_scale if new_scale <= MAX_SCALE
      end

      def zoom_out
        new_scale = @scale - 10
        self.scale = new_scale if new_scale >= MIN_SCALE
      end

      def on_dark_changed(dark)
        @markdown_view.dark = dark
      end

      def set_line_numbers
        show = Folio.settings.get_boolean('show-line-numbers')
        @markdown_view.show_line_numbers = show
      end

      def resize_toolbar
        @toolbar.resize_toolbar
      end

      def reset_scroll_position
        return unless @markdown_view.buffer

        start_iter = @markdown_view.buffer.get_start_iter
        @markdown_view.buffer.place_cursor(start_iter)
        @markdown_view.grab_focus
      end

      def format_selection_bold
        format_selection('**', '__')
      end

      def format_selection_italic
        format_selection('_', '*')
      end

      def format_selection_strikethrough
        format_selection('~~', '~')
      end

      def format_selection_highlight
        format_selection('==', '')
      end

      def insert_link
        buffer = @markdown_view.buffer
        buffer.begin_user_action

        selection_bounds = buffer.selection_bounds
        start_iter, end_iter = selection_bounds

        if start_iter.equal?(end_iter)
          # No selection - insert empty link
          buffer.insert_at_cursor('[Link]()')
          # Move cursor back into parentheses
          cursor = buffer.get_insert
          cursor_iter = buffer.get_iter_at_mark(cursor)
          cursor_iter.backward_chars(1)
          buffer.place_cursor(cursor_iter)
        else
          # Wrap selection in link syntax
          text = buffer.get_text(start_iter, end_iter, true)

          # Check if it looks like a URL
          if @markdown_view.check_if_bare_link(text)
            buffer.delete(start_iter, end_iter)
            buffer.insert_at_cursor("[](#{text})")
          else
            buffer.delete(start_iter, end_iter)
            buffer.insert_at_cursor("[#{text}]()")
          end
        end

        @markdown_view.grab_focus
        buffer.end_user_action
      end

      def insert_code_span
        format_selection('`', '')
      end

      def insert_horizontal_rule
        buffer = @markdown_view.buffer
        buffer.begin_user_action

        # Get current line
        cursor = buffer.get_insert
        cursor_iter = buffer.get_iter_at_mark(cursor)

        line_start = cursor_iter.copy
        line_start.set_line_offset(0)

        line_end = cursor_iter.copy
        line_end.forward_to_line_end

        current_line = buffer.get_text(line_start, line_end, true)

        unless current_line == '- - -'
          # Insert horizontal rule on new line
          if line_end.line_offset > 0
            buffer.insert(line_end, "\n- - -\n")
          else
            buffer.insert(line_start, "- - -\n")
          end
        end

        @markdown_view.grab_focus
        buffer.end_user_action
      end

      private

      def setup_ui
        # Toolbar
        @toolbar = Toolbar.new
        @toolbar.visible = @toolbar_enabled
        append(@toolbar)

        # Scrolled window with markdown view
        @scrolled_window = Gtk::ScrolledWindow.new
        @scrolled_window.hexpand = true
        @scrolled_window.vexpand = true

        @markdown_view = MarkdownView.new
        @markdown_view.hexpand = true
        @markdown_view.vexpand = true
        @scrolled_window.child = @markdown_view

        append(@scrolled_window)
      end

      def setup_settings
        # Bind settings
        Folio.settings.bind('toolbar-enabled', self, 'toolbar-enabled', Gio::SettingsBindFlags::DEFAULT)

        # Font settings
        note_font = Folio.settings.get_string('note-font')
        line_spacing = Folio.settings.get_string('line-spacing')
        set_note_font(note_font, line_spacing)

        # Scale from window state
        @scale = Folio.window_state_settings.get_int('text-scale')
        set_font_scale

        # URL detection
        @markdown_view.url_detection_level = Folio.settings.get_int('url-detection-level')

        # Line numbers
        set_line_numbers
      end

      def setup_signals
        @toolbar.signal_connect('heading-i-changed') do |_widget, level|
          on_heading_changed(level)
        end

        # Watch for settings changes
        Folio.settings.signal_connect('changed::note-font') do
          font = Folio.settings.get_string('note-font')
          spacing = Folio.settings.get_string('line-spacing')
          set_note_font(font, spacing)
        end

        Folio.settings.signal_connect('changed::line-spacing') do
          font = Folio.settings.get_string('note-font')
          spacing = Folio.settings.get_string('line-spacing')
          set_note_font(font, spacing)
        end
      end

      def format_selection(affix, alt_affix)
        buffer = @markdown_view.buffer
        buffer.begin_user_action

        # Try to remove existing formatting first
        unless @markdown_view.remove_formatting(affix) ||
               (!alt_affix.empty? && @markdown_view.remove_formatting(alt_affix))

          selection_bounds = buffer.selection_bounds
          start_iter, end_iter = selection_bounds

          if start_iter.equal?(end_iter)
            # No selection - find word boundaries
            find_word_selection(start_iter, end_iter)
          end

          # Insert formatting
          text = buffer.get_text(start_iter, end_iter, true)
          buffer.delete(start_iter, end_iter)
          buffer.insert_at_cursor("#{affix}#{text}#{affix}")
        end

        @markdown_view.grab_focus
        buffer.end_user_action
      end

      def find_word_selection(start_iter, end_iter)
        # Move start back to word boundary
        while !start_iter.starts_line && start_iter.char != ' ' && start_iter.char != "\t"
          break unless start_iter.backward_char
        end
        start_iter.forward_char if start_iter.char == ' ' || start_iter.char == "\t"

        # Move end forward to word boundary
        while !end_iter.ends_line && end_iter.char != ' ' && end_iter.char != "\t"
          break unless end_iter.forward_char
        end
      end

      def on_heading_changed(level)
        return unless @markdown_view.buffer

        cursor = @markdown_view.buffer.get_insert
        cursor_iter = @markdown_view.buffer.get_iter_at_mark(cursor)
        @markdown_view.set_title_level(cursor_iter.line, level)
      end

      def set_note_font(font, line_spacing)
        font_desc = Pango::FontDescription.from_string(font)

        css_provider = Gtk::CssProvider.new
        css = "textview { font-family: '#{font_desc.family}'; " \
              "font-weight: #{font_desc.weight}; " \
              "font-size: #{font_desc.size / Pango::SCALE}pt; " \
              "line-height: #{line_spacing.empty? ? '1.0' : line_spacing}; }"
        css_provider.load_from_data(css)

        @markdown_view.style_context.add_provider(css_provider, Gtk::STYLE_PROVIDER_PRIORITY_APPLICATION)
      end

      def set_font_scale
        css_provider = Gtk::CssProvider.new
        css = "textview { font-size: #{@scale / 100.0}em; }"
        css_provider.load_from_data(css)

        @markdown_view.style_context.add_provider(css_provider, Gtk::STYLE_PROVIDER_PRIORITY_APPLICATION)
        @markdown_view.scale = @scale
      end

      def update_toolbar_visibility
        @toolbar.visible = @is_editable && @toolbar_enabled && !@text_mode
      end
    end
  end
end
