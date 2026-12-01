#!/usr/bin/env bash
# Instala as peças do Android SDK que o lime 7.9 precisa.
set -euo pipefail
source tools/build.env

SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}}"
echo "Android SDK em: $SDK"
SDKM="$SDK/cmdline-tools/latest/bin/sdkmanager"
[ -x "$SDKM" ] || SDKM="$(find "$SDK/cmdline-tools" -name sdkmanager 2>/dev/null | head -1)"
if [ -z "${SDKM:-}" ] || [ ! -x "$SDKM" ]; then
  echo "::error::sdkmanager não encontrado em $SDK"
  exit 1
fi

# o sdkmanager novo precisa de Java 17; o build do lime usa Java 11 (configurado depois)
if [ -n "${JAVA_HOME_17_X64:-}" ]; then
  export JAVA_HOME="$JAVA_HOME_17_X64"
  export PATH="$JAVA_HOME/bin:$PATH"
fi

set +o pipefail
yes | "$SDKM" --sdk_root="$SDK" --licenses > /dev/null 2>&1 || true
set -o pipefail

"$SDKM" --sdk_root="$SDK" "platform-tools" "platforms;android-${ANDROID_PLATFORM}" "build-tools;${ANDROID_BUILD_TOOLS}"
echo "== SDK pronto =="
ls "$SDK/build-tools" || true
