#!/usr/bin/env bash
# Alinha e assina o APK com a chave FIXA. Uso: sign.sh <versionCode>
set -euo pipefail
source tools/build.env
VC="${1:?faltou o versionCode}"
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}}"
BT="$SDK/build-tools/$ANDROID_BUILD_TOOLS"

# Chave própria via Secrets do GitHub (opcional); senão usa a chave fixa do repositório
KS="$KEYSTORE_FILE"; KSPASS="$KEYSTORE_PASSWORD"; ALIAS="$KEY_ALIAS"; KPASS="$KEY_PASSWORD"
if [ -n "${ANDROID_KEYSTORE_BASE64:-}" ]; then
  echo "Usando keystore dos Secrets do GitHub"
  echo "$ANDROID_KEYSTORE_BASE64" | base64 -d > out/secret.keystore
  KS="out/secret.keystore"
  KSPASS="${ANDROID_KEYSTORE_PASSWORD:?faltou ANDROID_KEYSTORE_PASSWORD}"
  ALIAS="${ANDROID_KEY_ALIAS:?faltou ANDROID_KEY_ALIAS}"
  KPASS="${ANDROID_KEY_PASSWORD:-$KSPASS}"
fi

"$BT/zipalign" -p -f 4 out/unsigned.apk out/aligned.apk
"$BT/apksigner" sign --ks "$KS" --ks-pass "pass:$KSPASS" --ks-key-alias "$ALIAS" --key-pass "pass:$KPASS" --out out/VsZardy.apk out/aligned.apk
"$BT/apksigner" verify --print-certs out/VsZardy.apk | head -5

echo "== Conferindo versionCode =="
GOT="$("$BT/aapt" dump badging out/VsZardy.apk | sed -n "s/.*versionCode='\([0-9]*\)'.*/\1/p" | head -1)"
PKG="$("$BT/aapt" dump badging out/VsZardy.apk | sed -n "s/^package: name='\([^']*\)'.*/\1/p" | head -1)"
echo "pacote: $PKG   versionCode: $GOT   (esperado: $VC)"
if [ "$GOT" != "$VC" ]; then
  echo "::warning::versionCode do APK ($GOT) difere do esperado ($VC). O app ainda instala por cima se a assinatura for a mesma e o número não diminuir."
fi
echo "$PKG" > out/package.txt
echo "$GOT" > out/versioncode.txt
ls -lh out/VsZardy.apk
