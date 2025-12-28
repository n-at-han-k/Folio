#!/bin/bash
# Setup script for Folio Ruby GTK4 application

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCHEMA_DIR="${SCRIPT_DIR}/data"
SCHEMA_FILE="com.toolstack.Folio.gschema.xml"

echo "Setting up Folio Ruby GTK4..."

# Install Ruby dependencies
echo "Installing Ruby dependencies..."
cd "$SCRIPT_DIR"
if command -v bundle &> /dev/null; then
    bundle install
else
    echo "Warning: bundler not found. Please install gems manually:"
    echo "  gem install gtk4 adw gtksource5"
fi

# Compile and install GSettings schema
echo "Installing GSettings schema..."

# Check for user-level schema directory
USER_SCHEMA_DIR="${HOME}/.local/share/glib-2.0/schemas"

if [ ! -d "$USER_SCHEMA_DIR" ]; then
    mkdir -p "$USER_SCHEMA_DIR"
fi

# Copy schema file
cp "${SCHEMA_DIR}/${SCHEMA_FILE}" "$USER_SCHEMA_DIR/"

# Compile schemas
if command -v glib-compile-schemas &> /dev/null; then
    glib-compile-schemas "$USER_SCHEMA_DIR"
    echo "GSettings schema installed to ${USER_SCHEMA_DIR}"
else
    echo "Warning: glib-compile-schemas not found."
    echo "Please install glib2 development tools and run:"
    echo "  glib-compile-schemas ${USER_SCHEMA_DIR}"
fi

# Make bin/folio executable
chmod +x "${SCRIPT_DIR}/bin/folio"

echo ""
echo "Setup complete!"
echo ""
echo "To run Folio:"
echo "  cd ${SCRIPT_DIR}"
echo "  ./bin/folio"
echo ""
echo "Or add to your PATH:"
echo "  export PATH=\"\${PATH}:${SCRIPT_DIR}/bin\""
