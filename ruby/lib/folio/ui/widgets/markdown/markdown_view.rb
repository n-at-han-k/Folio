# frozen_string_literal: true

module Folio
  module UI
    # Markdown view with syntax highlighting
    class MarkdownView < GtkSource::View
      attr_accessor :text_mode, :dark, :theme_color, :font_monospace, :url_detection_level, :scale

      def initialize
        super

        @text_mode = false
        @dark = false
        @theme_color = Gdk::RGBA.new.tap { |c| c.parse('#2ec27eff') }
        @font_monospace = 'Monospace 10'
        @url_detection_level = 0
        @scale = 100
        @base_font_monospace_size = 10
        @text_tags = {}

        setup_regexes
        setup_view
        setup_signals
      end

      def buffer=(value)
        super
        return unless value

        update_color_scheme
        update_font

        # Setup buffer signals
        value.signal_connect('changed') { restyle_text_partial }
        value.signal_connect_after('paste-done') { restyle_text_all }
        value.signal_connect('notify::cursor-position') { restyle_text_cursor_partial }

        restyle_text_all
      end

      def get_title_level(line)
        start_iter = buffer.get_iter_at_line(line)
        end_iter = start_iter.copy
        end_iter.forward_to_line_end

        text = buffer.get_text(start_iter, end_iter, true)
        return 0 if text.nil? || text.empty?

        i = 0
        while i < 6 && i < text.length && text[i] == '#'
          i += 1
        end

        return 0 if i >= text.length || text[i] != ' '

        i
      end

      def set_title_level(line, level)
        old_level = get_title_level(line)
        return if old_level == level

        buffer.begin_user_action

        if level > old_level
          start_iter = buffer.get_iter_at_line(line)
          header_str = '#' * (level - old_level)
          header_str += ' ' if old_level == 0

          buffer.insert(start_iter, header_str)
        else
          start_iter = buffer.get_iter_at_line(line)
          end_iter = start_iter.copy
          end_iter.forward_chars(old_level - level)

          # Remove extra space if going back to normal text
          if level == 0
            test_iter = end_iter.copy
            test_iter.forward_chars(1)
            char = buffer.get_text(end_iter, test_iter, true)
            end_iter.forward_chars(1) if char == ' '
          end

          buffer.delete(start_iter, end_iter)
        end

        buffer.end_user_action
      end

      def check_if_bare_link(text)
        return false if text.nil? || text.empty?

        pattern = if @url_detection_level == 0
                    @is_bare_link
                  else
                    @is_bare_link_strict
                  end

        pattern.match?(text)
      end

      def check_if_email_link(text)
        return false if text.nil? || text.empty?

        @is_email_link.match?(text)
      end

      def remove_formatting(affix)
        # Get current cursor position
        cursor = buffer.get_insert
        cursor_iter = buffer.get_iter_at_mark(cursor)

        # Find formatting around cursor
        # This is a simplified implementation
        false
      end

      private

      def setup_view
        self.wrap_mode = Gtk::WrapMode::WORD_CHAR
        self.left_margin = 12
        self.right_margin = 12
        self.top_margin = 12
        self.bottom_margin = 12
        self.pixels_above_lines = 2
        self.pixels_below_lines = 2
        self.monospace = false

        # Load language for syntax highlighting
        lang_manager = GtkSource::LanguageManager.default
        language = lang_manager.get_language('markdown')
        buffer.language = language if buffer && language
      end

      def setup_signals
        signal_connect('notify::dark') { update_color_scheme }
        signal_connect('notify::theme-color') { update_color_scheme }
        signal_connect('notify::font-monospace') { update_font }
        signal_connect('notify::text-mode') { on_text_mode_changed }
      end

      def setup_regexes
        flags = Regexp::IGNORECASE

        @is_link = /\[([^\[]*?)\]\(([^\)\n]*?)\)/
        @is_bare_link = /((?:http|ftp|https|file):\/\/)?[\w_-]+(?:\.[\w_-]+)+[\w.,@?^=%&:\/~+#-]*[\w@?^=%&\/~+#-]/i
        @is_bare_link_strict = /((?:http|ftp|https|file):\/\/)+[\w_-]+(?:\.[\w_-]+)+[\w.,@?^=%&:\/~+#-]*[\w@?^=%&\/~+#-]/i
        @is_email_link = /[a-zA-Z0-9.!#$%&'*+\/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*/

        @is_bold_0 = /(\*\*)([^\* \t].*?(?<!\\|\*| |\t))(\*\*)/
        @is_bold_1 = /(__)([^_ \t].*?(?<!\\|_| |\t))(__)/
        @is_italic_0 = /(?<!\*)\*([^\* \t].*?(?<!\\|\*| |\t))\*(?!\*)/
        @is_italic_1 = /(?<!_)_([^_ \t].*?(?<!\\|_| |\t))_(?!_)/
        @is_strikethrough = /(~~)([^~ \t].*?(?<!\\|~| |\t))(~~)/
        @is_highlight = /(==)([^= \t].*?(?<!\\|=| |\t))(==)/
        @is_code_span = /(?<!`)`([^`]+)`(?!`)/
        @is_code_block = /^```[^`\n]*\n[\s\S]*?```$/m
        @is_horizontal_rule = /^[ ]{0,3}((-[ ]{0,2}){3,}|(_[ ]{0,2}){3,}|(\*[ ]{0,2}){3,})[ \t]*$/
        @is_blockquote = /^( {0,3}>( {0,4}>)*).*/
        @is_list_row = /^[\t ]*([-*+]|[0-9]+\.)+[\t ]+/
      end

      def h6_color
        rgba = get_text_color
        rgba.alpha = 0.6
        rgba
      end

      def marking_color
        rgba = get_text_color
        rgba.alpha = 0.6
        rgba
      end

      def url_color
        hsl = Color.rgb_to_hsl(Color.rgba_to_rgb(@theme_color))
        hsl.l = 0.42
        Color.rgb_to_rgba(Color.hsl_to_rgb(hsl))
      end

      def highlight_color
        rgb = Color.rgba_to_rgb(@theme_color)

        if @dark
          hsl = Color.rgb_to_hsl(rgb)
          hsl.s = [hsl.s * 1.2, 1.0].min
          hsl.l = 0.46
          rgba = Color.rgb_to_rgba(Color.hsl_to_rgb(hsl))
          rgba.alpha = 0.5
          rgba
        else
          rgb.r = [rgb.r * 1.8, 1.0].min
          rgb.g = [rgb.g * 2.0, 1.0].min
          rgb.b = [rgb.b * 1.4, 1.0].min
          hsl = Color.rgb_to_hsl(rgb)
          hsl.l = 0.82
          Color.rgb_to_rgba(Color.hsl_to_rgb(hsl))
        end
      end

      def block_color
        hsl = Color.rgb_to_hsl(Color.rgba_to_rgb(@theme_color))
        hsl.l = @dark ? 0.7 : 0.3
        hsl.s *= 0.64
        rgba = Color.rgb_to_rgba(Color.hsl_to_rgb(hsl))
        rgba.alpha = 0.1
        rgba
      end

      def get_text_color
        rgba = Gdk::RGBA.new
        rgba.red = @dark ? 1.0 : 0.0
        rgba.green = @dark ? 1.0 : 0.0
        rgba.blue = @dark ? 1.0 : 0.0
        rgba.alpha = 1.0
        rgba
      end

      def get_or_create_tag(name)
        buffer.tag_table.lookup(name) || buffer.create_tag(name)
      end

      def update_color_scheme
        return unless buffer

        # Set color scheme
        scheme_id = @dark ? 'Adwaita-dark' : 'Adwaita'
        scheme_manager = GtkSource::StyleSchemeManager.default
        scheme = scheme_manager.get_scheme(scheme_id)
        buffer.style_scheme = scheme if scheme

        return if @text_mode

        # Create/update text tags
        create_text_tags
      end

      def create_text_tags
        # Title tags
        6.times do |i|
          tag = get_or_create_tag("markdown-h#{i}")
          bold_f = (5 - [i, 4].min) / 5.0
          tag.weight = (600 + (bold_f * 300)).to_i
          scale_f = (5 - i) / 5.0
          tag.scale = 1.0 + Math.sqrt(scale_f) * 1.4
          tag.foreground_rgba = h6_color if i == 5
          @text_tags["h#{i}"] = tag
        end

        # URL tag
        @text_tags['url'] = get_or_create_tag('markdown-link').tap do |tag|
          tag.foreground_rgba = url_color
          tag.underline = Pango::Underline::SINGLE
        end

        # Bold tag
        @text_tags['bold'] = get_or_create_tag('markdown-bold').tap do |tag|
          tag.weight = 700
        end

        # Italic tag
        @text_tags['italic'] = get_or_create_tag('markdown-italic').tap do |tag|
          tag.style = Pango::Style::ITALIC
        end

        # Strikethrough tag
        @text_tags['strikethrough'] = get_or_create_tag('markdown-strikethrough').tap do |tag|
          tag.strikethrough = true
        end

        # Highlight tag
        @text_tags['highlight'] = get_or_create_tag('markdown-highlight').tap do |tag|
          tag.background_rgba = highlight_color
        end

        # Code span tag
        @text_tags['code'] = get_or_create_tag('markdown-code-span').tap do |tag|
          tag.background_rgba = block_color
          tag.font = @font_monospace
        end

        # Code block tag
        @text_tags['code_block'] = get_or_create_tag('markdown-code-block').tap do |tag|
          tag.left_margin = 16
          tag.font = @font_monospace
        end

        # Hidden tag
        @text_tags['hidden'] = get_or_create_tag('hidden-character').tap do |tag|
          tag.size = 0
        end
      end

      def update_font
        return unless buffer
        return unless @text_tags['code']

        @text_tags['code'].font = @font_monospace
        @text_tags['code_block']&.font = @font_monospace
      end

      def on_text_mode_changed
        if @text_mode
          remove_all_formatting
        else
          update_color_scheme
          restyle_text_all
        end
      end

      def remove_all_formatting
        return unless buffer

        start_iter = buffer.get_start_iter
        end_iter = buffer.get_end_iter

        @text_tags.each_value do |tag|
          buffer.remove_tag(tag, start_iter, end_iter)
        end
      end

      def restyle_text_partial
        return if @text_mode

        restyle_text_format(true)
        restyle_text_cursor(true)
      end

      def restyle_text_cursor_partial
        restyle_text_cursor(true)
      end

      def restyle_text_all
        restyle_text_format(false)
        restyle_text_cursor(false)
      end

      def restyle_text_format(only_changed_line = false)
        return if @text_mode
        return unless buffer

        if only_changed_line
          cursor = buffer.get_insert
          cursor_iter = buffer.get_iter_at_mark(cursor)
          format_line(cursor_iter.line)
        else
          (0...buffer.line_count).each { |line| format_line(line) }
        end
      end

      def restyle_text_cursor(only_changed_line = false)
        return if @text_mode
        return unless buffer

        if only_changed_line
          cursor = buffer.get_insert
          cursor_iter = buffer.get_iter_at_mark(cursor)
          format_line_cursor(cursor_iter.line)
        else
          (0...buffer.line_count).each { |line| format_line_cursor(line) }
        end
      end

      def format_line(line)
        return unless buffer

        line_start = buffer.get_iter_at_line(line)
        line_end = line_start.copy
        line_end.forward_to_line_end

        # Skip newline-only lines
        return if line_start.char == "\n"

        line_text = buffer.get_text(line_start, line_end, true)

        # Remove existing formatting
        remove_line_formatting(line_start, line_end)

        # Apply formatting
        format_heading(line)
        format_bold(line, line_text)
        format_italic(line, line_text)
        format_strikethrough(line, line_text)
        format_highlight(line, line_text)
        format_code_span(line, line_text)
        format_link(line, line_text)
      end

      def format_line_cursor(line)
        # Cursor-based formatting for hiding markdown syntax
        # This is a simplified implementation
      end

      def remove_line_formatting(start_iter, end_iter)
        @text_tags.each_value do |tag|
          buffer.remove_tag(tag, start_iter, end_iter)
        end
      end

      def format_heading(line)
        level = get_title_level(line)
        return if level == 0

        tag = @text_tags["h#{level - 1}"]
        return unless tag

        line_start = buffer.get_iter_at_line(line)
        line_end = line_start.copy
        line_end.forward_to_line_end

        buffer.apply_tag(tag, line_start, line_end)
      end

      def format_bold(line, text)
        apply_regex_formatting(@is_bold_0, @text_tags['bold'], line, text)
        apply_regex_formatting(@is_bold_1, @text_tags['bold'], line, text)
      end

      def format_italic(line, text)
        apply_regex_formatting(@is_italic_0, @text_tags['italic'], line, text)
        apply_regex_formatting(@is_italic_1, @text_tags['italic'], line, text)
      end

      def format_strikethrough(line, text)
        apply_regex_formatting(@is_strikethrough, @text_tags['strikethrough'], line, text)
      end

      def format_highlight(line, text)
        apply_regex_formatting(@is_highlight, @text_tags['highlight'], line, text)
      end

      def format_code_span(line, text)
        apply_regex_formatting(@is_code_span, @text_tags['code'], line, text, include_markers: true)
      end

      def format_link(line, text)
        tag = @text_tags['url']
        return unless tag

        text.scan(@is_link) do
          match = Regexp.last_match
          start_pos = match.begin(0)
          end_pos = match.end(0)

          start_iter = buffer.get_iter_at_line_index(line, start_pos)
          end_iter = buffer.get_iter_at_line_index(line, end_pos)

          buffer.apply_tag(tag, start_iter, end_iter)
        end
      end

      def apply_regex_formatting(regex, tag, line, text, include_markers: false)
        return unless tag

        text.scan(regex) do
          match = Regexp.last_match

          if include_markers
            start_pos = match.begin(0)
            end_pos = match.end(0)
          else
            # For patterns with capture groups, use group 2 (the content)
            if match.captures.length >= 2
              start_pos = match.begin(2)
              end_pos = match.end(2)
            else
              start_pos = match.begin(1)
              end_pos = match.end(1)
            end
          end

          next unless start_pos && end_pos

          start_iter = buffer.get_iter_at_line_index(line, start_pos)
          end_iter = buffer.get_iter_at_line_index(line, end_pos)

          buffer.apply_tag(tag, start_iter, end_iter)
        end
      end
    end
  end
end
