#!/usr/bin/env bash
# Compila o APK. Uso: build.sh <versionCode>
set -uo pipefail
source tools/build.env
VC="${1:?faltou o versionCode}"

SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}}"

echo "== versionCode deste build: $VC =="
# o versionCode sobe a cada build -> o Android aceita instalar por cima do app anterior
sed -i "s|<meta build=\"[0-9]*\" if=\"android\" />|<meta build=\"$VC\" if=\"android\" />|" Project.xml
grep -n '<meta build' Project.xml || echo "::warning::linha <meta build> não encontrada no Project.xml"

echo "== Configurando o lime =="
haxelib run lime config ANDROID_SDK "$SDK"
haxelib run lime config ANDROID_NDK_ROOT "${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}"
haxelib run lime config JAVA_PATH "${JAVA_HOME:-}"
haxelib run lime config ANDROID_SETUP true

FLAGS="-final"
for a in $ARCHS; do FLAGS="$FLAGS -$a"; done
if [ "${ENABLE_LUA:-0}" = "1" ]; then FLAGS="$FLAGS -DENABLE_LUA"; fi

export HXCPP_COMPILE_THREADS="$(nproc)"
export HXCPP_COMPILE_CACHE="$HOME/.hxcpp_cache"
mkdir -p "$HXCPP_COMPILE_CACHE"

echo "== lime build android $FLAGS =="
haxelib run lime build android $FLAGS 2>&1 | tee build.log
code="${PIPESTATUS[0]}"

if [ "$code" != "0" ]; then
  echo "::error::A compilação falhou (código $code). Veja o resumo de erros abaixo e o artefato build-log."
  {
    echo "## ❌ A compilação falhou"
    echo
    echo "Primeiros erros do log (copie e mande para o suporte):"
    echo '```'
    grep -n -i -E "error|Error:|not found|undefined reference|FAILED|cannot find" build.log | head -40
    echo '```'
    echo
    echo "Últimas linhas:"
    echo '```'
    tail -n 40 build.log
    echo '```'
  } >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  exit "$code"
fi

APK="$(find export -name '*.apk' -path '*release*' | head -1)"
[ -n "$APK" ] || APK="$(find export -name '*.apk' | head -1)"
if [ -z "$APK" ]; then
  echo "::error::A compilação terminou mas nenhum .apk foi encontrado em export/."
  find export -maxdepth 6 -type d | head -40
  exit 1
fi
echo "APK encontrado: $APK"
mkdir -p out
cp "$APK" out/unsigned.apk
