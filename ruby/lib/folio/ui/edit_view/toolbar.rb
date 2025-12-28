# frozen_string_literal: true

module Folio
  module UI
    # Formatting toolbar for the markdown editor
    class Toolbar < Gtk::Box
      attr_reader :heading_i, :compacted

      def initialize
        super(orientation: :horizontal, spacing: 6)

        @heading_i = 0
        @compacted = false

        add_css_class('toolbar')
        setup_buttons
      end

      def heading_i=(value)
        @heading_i = value
        update_heading_button
      end

      def resize_toolbar
        # Check if we need to compact the toolbar
        # This is simplified - in real implementation would check parent width
      end

      private

      def setup_buttons
        # Heading selector
        @heading_button = Gtk::MenuButton.new
        @heading_button.icon_name = 'format-text-heading-symbolic'
        @heading_button.tooltip_text = 'Heading Level'
        @heading_button.add_css_class('flat')

        heading_popover = create_heading_popover
        @heading_button.popover = heading_popover
        append(@heading_button)

        append(Gtk::Separator.new(:vertical))

        # Bold button
        bold_button = create_format_button('format-text-bold-symbolic', 'Bold (Ctrl+B)', 'format-bold')
        append(bold_button)

        # Italic button
        italic_button = create_format_button('format-text-italic-symbolic', 'Italic (Ctrl+I)', 'format-italic')
        append(italic_button)

        # Strikethrough button
        strike_button = create_format_button('format-text-strikethrough-symbolic', 'Strikethrough (Ctrl+T)', 'format-strikethrough')
        append(strike_button)

        # Highlight button
        highlight_button = create_format_button('edit-select-all-symbolic', 'Highlight (Ctrl+H)', 'format-highlight')
        append(highlight_button)

        append(Gtk::Separator.new(:vertical))

        # Link button
        link_button = create_format_button('insert-link-symbolic', 'Insert Link (Ctrl+K)', 'insert-link')
        append(link_button)

        # Code button
        code_button = create_format_button('code-symbolic', 'Code Span', 'insert-code-span')
        append(code_button)

        # Horizontal rule button
        hr_button = create_format_button('view-more-horizontal-symbolic', 'Horizontal Rule (Ctrl+Enter)', 'insert-horizontal-rule')
        append(hr_button)
      end

      def create_format_button(icon_name, tooltip, action_name)
        button = Gtk::Button.new
        button.icon_name = icon_name
        button.tooltip_text = tooltip
        button.add_css_class('flat')
        button.action_name = "win.#{action_name}"
        button
      end

      def create_heading_popover
        popover = Gtk::Popover.new
        box = Gtk::Box.new(:vertical, 4)
        box.margin_top = 6
        box.margin_bottom = 6
        box.margin_start = 6
        box.margin_end = 6

        # Normal text
        normal_button = Gtk::Button.new(label: 'Normal Text')
        normal_button.add_css_class('flat')
        normal_button.signal_connect('clicked') do
          set_heading_level(0)
          popover.popdown
        end
        box.append(normal_button)

        # Heading levels 1-6
        (1..6).each do |level|
          button = Gtk::Button.new(label: "Heading #{level}")
          button.add_css_class('flat')
          button.signal_connect('clicked') do
            set_heading_level(level)
            popover.popdown
          end
          box.append(button)
        end

        popover.child = box
        popover
      end

      def update_heading_button
        if @heading_i == 0
          @heading_button.label = nil
          @heading_button.icon_name = 'format-text-heading-symbolic'
        else
          @heading_button.icon_name = nil
          @heading_button.label = "H#{@heading_i}"
        end
      end

      def set_heading_level(level)
        @heading_i = level
        update_heading_button
        signal_emit('heading-i-changed', level)
      end

      # Define signal
      type_register
      signal_new('heading-i-changed',
                 GLib::Signal::RUN_FIRST,
                 nil,
                 GLib::Type['void'],
                 GLib::Type['gint'])
    end
  end
end
