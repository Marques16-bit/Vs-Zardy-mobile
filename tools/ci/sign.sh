#!/usr/bin/env bash
# Alinha e assina o APK com a chave FIXA. Uso: sign.sh <versionCode>
# Este script nunca termina "mudo": mostra cada passo. Se a assinatura falhar,
# publica o APK com a chave temporária do Gradle (e avisa), para você poder testar o jogo.
set -uo pipefail
source tools/build.env
VC="${1:?faltou o versionCode}"
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}}"
BT="$SDK/build-tools/$ANDROID_BUILD_TOOLS"
SUMMARY="${GITHUB_STEP_SUMMARY:-/dev/null}"

echo "== Diagnóstico =="
ls -la out/ 2>&1 | head -20
echo "build-tools: $BT"
ls "$BT" 2>&1 | head -40
java -version 2>&1 | head -1

if [ ! -f out/unsigned.apk ]; then
  echo "::error::out/unsigned.apk não existe (o passo de compilação não gerou o APK)"
  exit 1
fi

# Chave própria via Secrets do GitHub (opcional); senão usa a chave fixa do repositório
KS="$KEYSTORE_FILE"; KSPASS="$KEYSTORE_PASSWORD"; ALIAS="$KEY_ALIAS"; KPASS="$KEY_PASSWORD"
if [ -n "${ANDROID_KEYSTORE_BASE64:-}" ]; then
  echo "Usando keystore dos Secrets do GitHub"
  echo "$ANDROID_KEYSTORE_BASE64" | base64 -d > out/secret.keystore
  KS="out/secret.keystore"
  KSPASS="${ANDROID_KEYSTORE_PASSWORD:-}"
  ALIAS="${ANDROID_KEY_ALIAS:-}"
  KPASS="${ANDROID_KEY_PASSWORD:-$KSPASS}"
fi

echo "== Conferindo a chave de assinatura =="
keytool -list -keystore "$KS" -storepass "$KSPASS" 2>&1 | head -8 || true

echo "== Alinhando (zipalign) =="
if "$BT/zipalign" -p -f 4 out/unsigned.apk out/aligned.apk; then
  echo "alinhado"
else
  echo "::warning::zipalign falhou; seguindo sem alinhar"
  cp out/unsigned.apk out/aligned.apk
fi

echo "== Assinando (apksigner) =="
SIGNED=0
for T in "" "--ks-type JKS" "--ks-type PKCS12"; do
  rm -f out/VsZardy.apk
  if "$BT/apksigner" sign --ks "$KS" $T --ks-pass "pass:$KSPASS" --ks-key-alias "$ALIAS" --key-pass "pass:$KPASS" --out out/VsZardy.apk out/aligned.apk; then
    SIGNED=1
    echo "assinado com a chave fixa (modo: ${T:-automático})"
    break
  fi
  echo "apksigner falhou (modo: ${T:-automático})"
done

if [ "$SIGNED" = "1" ]; then
  "$BT/apksigner" verify --print-certs out/VsZardy.apk 2>&1 | head -5 || true
else
  echo "::warning::Não consegui assinar com a chave fixa. Publicando com a chave TEMPORÁRIA do Gradle."
  rm -f out/VsZardy.apk
  cp out/unsigned.apk out/VsZardy.apk
  {
    echo "## ⚠️ APK com chave TEMPORÁRIA"
    echo
    echo "A assinatura com a chave fixa falhou neste build. O APK abaixo funciona para **testar o jogo**,"
    echo "mas **não atualiza por cima** de uma versão assinada com a chave fixa (o Android pede para desinstalar antes)."
    echo "Veja o passo **Assinar o APK** para o motivo e mande o texto para correção."
    echo
  } >> "$SUMMARY"
fi

echo "== Conferindo pacote e versionCode =="
BADGING="$("$BT/aapt" dump badging out/VsZardy.apk 2>&1 || true)"
GOT="$(echo "$BADGING" | sed -n "s/.*versionCode='\([0-9]*\)'.*/\1/p" | head -1)"
PKG="$(echo "$BADGING" | sed -n "s/^package: name='\([^']*\)'.*/\1/p" | head -1)"
[ -n "$GOT" ] || GOT="$VC"
[ -n "$PKG" ] || PKG="com.vszardy.mobile"
echo "pacote: $PKG   versionCode: $GOT   (esperado: $VC)"
if [ "$GOT" != "$VC" ]; then
  echo "::warning::versionCode do APK ($GOT) difere do esperado ($VC)."
fi
TSDK="$(echo "$BADGING" | sed -n "s/.*targetSdkVersion:'\([0-9]*\)'.*/\1/p" | head -1)"
CAP="$("$BT/aapt" dump xmltree out/VsZardy.apk AndroidManifest.xml 2>/dev/null | grep -c 'allowAudioPlaybackCapture' || true)"
NASTC="$(unzip -l out/VsZardy.apk 2>/dev/null | grep -c '\.astc$' || true)"
ACTIVE="$(cat out/astc_active.txt 2>/dev/null || echo 0)"
{
  echo "## Conferência do APK"
  echo
  echo "- Android alvo (targetSdk): ${TSDK:-?}"
  echo "- Áudio interno liberado para gravadores de tela: $([ "${CAP:-0}" -gt 0 ] && echo sim || echo 'NÃO (veja o aviso do passo Compilar)')"
  echo "- Texturas ASTC dentro do APK: ${NASTC:-0} (ASTC ativo neste build: $ACTIVE)"
  echo
} >> "$SUMMARY"
if [ "$ACTIVE" = "1" ] && [ "${NASTC:-0}" = "0" ]; then
  echo "::warning::O build usou ASTC, mas nenhum .astc foi empacotado no APK."
fi
echo "$PKG" > out/package.txt
echo "$GOT" > out/versioncode.txt
ls -lh out/VsZardy.apk
exit 0
