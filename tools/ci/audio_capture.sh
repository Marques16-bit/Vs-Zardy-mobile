#!/usr/bin/env bash
# Libera a gravação de ÁUDIO INTERNO do jogo (Android 10+).
#
# Apps que miram o Android 10+ só podem ter o som capturado por gravadores de tela se o manifest
# declarar android:allowAudioPlaybackCapture="true". O lime não oferece esse atributo, então o CI:
#   1) edita o AndroidManifest.xml que o lime gerou,
#   2) roda o gradle de novo (rápido: as bibliotecas nativas já estão compiladas).
# Se algo falhar, o APK original (sem a liberação) continua valendo.
#
# Uso (dentro do build.sh): source tools/ci/audio_capture.sh ; enable_audio_capture   (usa/atualiza a variável APK)

enable_audio_capture() {
  local MF GR DIR TASK NEWAPK
  MF="$(find export -path '*src/main/AndroidManifest.xml' 2>/dev/null | head -1)"
  if [ -z "$MF" ]; then
    echo "::warning::AndroidManifest.xml não encontrado em export/; áudio interno não liberado."
    return 1
  fi
  if grep -q 'allowAudioPlaybackCapture' "$MF"; then
    echo "O manifest já libera a captura de áudio."
    return 0
  fi
  GR="$(find export -name gradlew 2>/dev/null | head -1)"
  if [ -z "$GR" ]; then
    echo "::warning::gradlew não encontrado; áudio interno não liberado."
    return 1
  fi
  DIR="$(cd "$(dirname "$GR")" && pwd)"

  cp "$MF" "$MF.bak"
  sed -i '0,/<application/s//<application android:allowAudioPlaybackCapture="true"/' "$MF"
  if ! grep -q 'allowAudioPlaybackCapture' "$MF"; then
    echo "::warning::Não consegui editar o manifest; áudio interno não liberado."
    cp "$MF.bak" "$MF"
    return 1
  fi

  case "$APK" in
    */debug/*) TASK=assembleDebug ;;
    *) TASK=assembleRelease ;;
  esac
  echo "== Reempacotando o APK com captura de áudio interno (gradle $TASK) =="
  ( cd "$DIR" && bash ./gradlew "$TASK" --no-daemon ) > gradle-audio.log 2>&1
  if [ $? -ne 0 ]; then
    echo "::warning::O gradle falhou ao reempacotar; mantendo o APK sem a liberação de áudio interno."
    tail -n 25 gradle-audio.log
    cp "$MF.bak" "$MF"
    return 1
  fi

  NEWAPK="$(find "$DIR" -name '*.apk' -path '*outputs/apk*' -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)"
  if [ -z "$NEWAPK" ]; then
    echo "::warning::APK novo não encontrado depois do gradle."
    return 1
  fi
  APK="$NEWAPK"
  echo "APK com áudio interno liberado: $APK"
  return 0
}
