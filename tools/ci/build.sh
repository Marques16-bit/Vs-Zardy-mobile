#!/usr/bin/env bash
# Compila o APK. Uso: build.sh <versionCode>
#
# Ordem: (1) comprime as texturas em ASTC (só aqui, no runner do GitHub; o repositório não muda)
#        (2) compila com ASTC
#        (3) se a compilação com ASTC falhar, desfaz o ASTC e compila de novo SEM ele,
#            para você sempre receber um APK (o motivo do erro vai para o Summary).
set -uo pipefail
source tools/build.env
VC="${1:?faltou o versionCode}"
SUMMARY="${GITHUB_STEP_SUMMARY:-/dev/null}"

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

export HXCPP_COMPILE_THREADS="$(nproc)"
export HXCPP_COMPILE_CACHE="$HOME/.hxcpp_cache"
mkdir -p "$HXCPP_COMPILE_CACHE" out

run_lime() {
  local FLAGS="-final"
  for a in $ARCHS; do FLAGS="$FLAGS -$a"; done
  if [ "${ENABLE_LUA:-0}" = "1" ]; then FLAGS="$FLAGS -DENABLE_LUA"; fi
  FLAGS="$FLAGS $1"
  echo "== lime build android $FLAGS =="
  haxelib run lime build android $FLAGS 2>&1 | tee build.log
  return "${PIPESTATUS[0]}"
}

error_excerpt() {
  grep -n -i -E "error|Error:|not found|undefined reference|FAILED|cannot find" build.log | head -30
}

# ---------- (1) texturas ASTC ----------
ASTC_ACTIVE=0
if [ "${ENABLE_ASTC:-0}" = "1" ]; then
  echo "== Comprimindo texturas (ASTC) =="
  if python3 tools/ci/compress_textures.py compress; then
    ASTC_ACTIVE=1
  else
    echo "::warning::A compressão ASTC falhou; seguindo com PNG."
    python3 tools/ci/compress_textures.py restore || true
  fi
fi

EXTRA=""
[ "$ASTC_ACTIVE" = "1" ] || EXTRA="-DNO_ASTC"

# ---------- (2) compilar ----------
run_lime "$EXTRA"
code=$?

# ---------- (3) plano B: sem ASTC ----------
if [ "$code" != "0" ] && [ "$ASTC_ACTIVE" = "1" ]; then
  echo "::warning::A compilação COM ASTC falhou. Desfazendo o ASTC e compilando de novo sem ele."
  {
    echo "## ⚠️ A compilação com ASTC falhou — gerando o APK sem ASTC"
    echo
    echo "Erros da tentativa com ASTC (mande este texto para correção):"
    echo '```'
    error_excerpt
    echo '```'
    echo
  } >> "$SUMMARY"
  cp build.log build-astc.log
  # deixa o motivo dentro do APK (aparece em Options > Mobile Settings > ASTC Textures)
  mkdir -p assets/preload
  { echo "build fallback: $(grep -m1 -i -E 'error' build.log | cut -c1-200)"; } > assets/preload/astc_status.txt
  python3 tools/ci/compress_textures.py restore || true
  ASTC_ACTIVE=0
  rm -rf export
  run_lime "-DNO_ASTC"
  code=$?
fi

if [ "$code" != "0" ]; then
  echo "::error::A compilação falhou (código $code). Veja o resumo de erros abaixo e o artefato build-log."
  {
    echo "## ❌ A compilação falhou"
    echo
    echo "Primeiros erros do log (copie e mande para o suporte):"
    echo '```'
    error_excerpt
    echo '```'
    echo
    echo "Últimas linhas:"
    echo '```'
    tail -n 40 build.log
    echo '```'
  } >> "$SUMMARY"
  exit "$code"
fi

APK="$(find export -name '*.apk' -path '*release*' | head -1)"
[ -n "$APK" ] || APK="$(find export -name '*.apk' | head -1)"
if [ -z "$APK" ]; then
  echo "::error::A compilação terminou mas nenhum .apk foi encontrado em export/."
  find export -maxdepth 6 -type d | head -40
  exit 1
fi
echo "APK encontrado: $APK  (ASTC ativo: $ASTC_ACTIVE)"
mkdir -p out

# libera a gravação de áudio interno (se falhar, segue com o APK que já temos)
source tools/ci/audio_capture.sh
enable_audio_capture || echo "::warning::Seguindo sem a liberação de áudio interno."

cp "$APK" out/unsigned.apk
echo "$ASTC_ACTIVE" > out/astc_active.txt
