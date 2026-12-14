#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v flutter >/dev/null 2>&1; then
  echo "Flutter SDK (3.27 or newer) is required: https://docs.flutter.dev/get-started/install/linux" >&2
  exit 1
fi

if [ ! -f linux/CMakeLists.txt ]; then
  flutter create --platforms=linux --project-name terbian --org com.terbian .
  rm -f test/widget_test.dart
fi

if ! grep -q "terbian_core" linux/CMakeLists.txt; then
  cat >> linux/CMakeLists.txt <<'CMAKE'

add_subdirectory("${CMAKE_CURRENT_SOURCE_DIR}/../native" "${CMAKE_BINARY_DIR}/terbian_native")
install(FILES "$<TARGET_FILE:terbian_core>" DESTINATION "${INSTALL_BUNDLE_LIB_DIR}" COMPONENT Runtime)
CMAKE
fi

if [ -f linux/runner/my_application.cc ]; then
  sed -i 's/"terbian"/"Terbian"/g' linux/runner/my_application.cc
  sed -i 's/gboolean use_header_bar = TRUE;/gboolean use_header_bar = FALSE;/' linux/runner/my_application.cc
  sed -i 's/gtk_widget_show(GTK_WIDGET(window));/gtk_widget_realize(GTK_WIDGET(window));/' linux/runner/my_application.cc
fi

flutter pub get
echo
echo "Ready. Run:    flutter run -d linux --release   (debug mode is much slower)"
echo "Release build: flutter build linux --release  (output: build/linux/x64/release/bundle)"
