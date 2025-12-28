# frozen_string_literal: true

module Folio
  module UI
    # Sidebar bar showing notebooks
    class NotebooksBar < Gtk::Box
      attr_accessor :all_button_enabled

      def initialize
        super(orientation: :vertical, spacing: 0)

        @all_button_enabled = false
        @window = nil

        add_css_class('notebooks-bar')
        setup_ui
      end

      def init(window)
        @window = window
        update_notebooks
      end

      def update_notebooks
        return unless @window

        # Clear existing items
        @notebooks_list.remove_all if @notebooks_list.respond_to?(:remove_all)

        # Add notebooks from provider
        provider = @window.window_model.notebook_provider
        provider.notebooks.each do |notebook|
          item = create_notebook_item(notebook)
          @notebooks_list.append(item)
        end
      end

      private

      def setup_ui
        # Header with new notebook button
        header = Gtk::Box.new(:horizontal, 6)
        header.margin_top = 6
        header.margin_bottom = 6
        header.margin_start = 6
        header.margin_end = 6

        new_button = Gtk::Button.new
        new_button.icon_name = 'list-add-symbolic'
        new_button.tooltip_text = 'New Notebook'
        new_button.add_css_class('flat')
        new_button.action_name = 'app.new-notebook'
        header.append(new_button)

        append(header)

        # All notes button
        @all_button = Gtk::Button.new(label: Strings::ALL_NOTES)
        @all_button.add_css_class('flat')
        @all_button.visible = @all_button_enabled
        @all_button.signal_connect('clicked') do
          @window&.window_model&.set_all
        end
        append(@all_button)

        # Notebooks list
        @scrolled = Gtk::ScrolledWindow.new
        @scrolled.hexpand = true
        @scrolled.vexpand = true
        @scrolled.hscrollbar_policy = Gtk::PolicyType::NEVER

        @notebooks_list = Gtk::Box.new(:vertical, 2)
        @notebooks_list.margin_top = 6
        @notebooks_list.margin_bottom = 6
        @notebooks_list.margin_start = 6
        @notebooks_list.margin_end = 6

        @scrolled.child = @notebooks_list
        append(@scrolled)

        # Trash button
        trash_button = Gtk::Button.new
        trash_button.add_css_class('flat')

        trash_box = Gtk::Box.new(:horizontal, 6)
        trash_icon = Gtk::Image.new(icon_name: 'user-trash-symbolic')
        trash_label = Gtk::Label.new(Strings::TRASH)
        trash_label.hexpand = true
        trash_label.xalign = 0
        trash_box.append(trash_icon)
        trash_box.append(trash_label)

        trash_button.child = trash_box
        trash_button.margin_start = 6
        trash_button.margin_end = 6
        trash_button.margin_bottom = 6
        trash_button.signal_connect('clicked') do
          @window&.window_model&.set_trash(@window.window_model.notebook_provider.trash)
        end
        append(trash_button)
      end

      def create_notebook_item(notebook)
        button = Gtk::Button.new
        button.add_css_class('flat')

        box = Gtk::Box.new(:horizontal, 8)

        # Color indicator
        color_box = Gtk::DrawingArea.new
        color_box.set_size_request(24, 24)
        color_box.set_draw_func do |_widget, cr, width, height|
          Gdk.cairo_set_source_rgba(cr, notebook.color)
          cr.arc(width / 2.0, height / 2.0, 10, 0, 2 * Math::PI)
          cr.fill

          # Draw initial
          cr.set_source_rgb(1, 1, 1)
          cr.select_font_face('Sans', Cairo::FONT_SLANT_NORMAL, Cairo::FONT_WEIGHT_BOLD)
          cr.set_font_size(12)

          initial = notebook.name[0]&.upcase || 'N'
          extents = cr.text_extents(initial)
          x = (width - extents.width) / 2 - extents.x_bearing
          y = (height - extents.height) / 2 - extents.y_bearing
          cr.move_to(x, y)
          cr.show_text(initial)
        end
        box.append(color_box)

        # Name label
        label = Gtk::Label.new(notebook.name)
        label.hexpand = true
        label.xalign = 0
        label.ellipsize = Pango::EllipsizeMode::END
        box.append(label)

        button.child = box

        button.signal_connect('clicked') do
          @window&.window_model&.set_notebook(notebook)
        end

        # Right-click menu
        gesture = Gtk::GestureClick.new
        gesture.button = Gdk::BUTTON_SECONDARY
        gesture.signal_connect('pressed') do |_gesture, _n, x, y|
          show_notebook_menu(button, notebook, x, y)
        end
        button.add_controller(gesture)

        button
      end

      def show_notebook_menu(widget, notebook, x, y)
        menu = Gio::Menu.new
        menu.append('Edit', 'app.edit-notebook')
        menu.append('Delete', 'app.delete-notebook')

        popover = Gtk::PopoverMenu.new
        popover.menu_model = menu
        popover.set_parent(widget)
        popover.pointing_to = Gdk::Rectangle.new(x.to_i, y.to_i, 1, 1)
        popover.popup
      end
    end
  end
end
