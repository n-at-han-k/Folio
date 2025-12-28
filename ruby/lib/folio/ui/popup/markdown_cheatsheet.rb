# frozen_string_literal: true

module Folio
  module UI
    # Markdown cheatsheet dialog
    class MarkdownCheatsheet < Adw::Dialog
      def initialize(app)
        super()

        @app = app
        self.title = Strings::MARKDOWN_CHEATSHEET
        self.content_width = 500
        self.content_height = 600

        setup_ui
      end

      private

      def setup_ui
        box = Gtk::Box.new(:vertical, 0)

        # Header
        header = Adw::HeaderBar.new
        header.show_end_title_buttons = true

        title_label = Gtk::Label.new(Strings::MARKDOWN_CHEATSHEET)
        title_label.add_css_class('title')
        header.title_widget = title_label

        box.append(header)

        # Content
        scrolled = Gtk::ScrolledWindow.new
        scrolled.hexpand = true
        scrolled.vexpand = true

        content = Gtk::Box.new(:vertical, 12)
        content.margin_top = 12
        content.margin_bottom = 12
        content.margin_start = 12
        content.margin_end = 12

        # Cheatsheet sections
        add_section(content, 'Headers', [
          '# Heading 1',
          '## Heading 2',
          '### Heading 3',
          '#### Heading 4',
          '##### Heading 5',
          '###### Heading 6'
        ])

        add_section(content, 'Emphasis', [
          '*italic* or _italic_',
          '**bold** or __bold__',
          '~~strikethrough~~',
          '==highlight=='
        ])

        add_section(content, 'Links', [
          '[Link text](URL)',
          'https://example.com (auto-linked)'
        ])

        add_section(content, 'Code', [
          '`inline code`',
          '```\ncode block\n```'
        ])

        add_section(content, 'Lists', [
          '- Unordered item',
          '* Unordered item',
          '+ Unordered item',
          '1. Ordered item'
        ])

        add_section(content, 'Other', [
          '> Blockquote',
          '---\nHorizontal rule',
          '| Table | Header |'
        ])

        add_section(content, 'Keyboard Shortcuts', [
          'Ctrl+B: Bold',
          'Ctrl+I: Italic',
          'Ctrl+T: Strikethrough',
          'Ctrl+H: Highlight',
          'Ctrl+K: Insert Link',
          'Ctrl+Enter: Horizontal Rule',
          'Ctrl+S: Save',
          'Ctrl+N: New Note',
          'Ctrl+F: Search Notes'
        ])

        scrolled.child = content
        box.append(scrolled)

        self.child = box
      end

      def add_section(parent, title, items)
        group = Adw::PreferencesGroup.new
        group.title = title

        items.each do |item|
          row = Adw::ActionRow.new
          row.title = item

          # Copy button
          copy_button = Gtk::Button.new
          copy_button.icon_name = 'edit-copy-symbolic'
          copy_button.valign = Gtk::Align::CENTER
          copy_button.add_css_class('flat')
          copy_button.signal_connect('clicked') do
            clipboard = Gdk::Display.default.clipboard
            clipboard.set(item.split("\n").first)
          end
          row.add_suffix(copy_button)

          group.add(row)
        end

        parent.append(group)
      end
    end
  end
end
