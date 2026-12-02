#!/usr/bin/env bash
# Instala as bibliotecas Haxe nas versões fixas de tools/build.env
set -euo pipefail
source tools/build.env

haxelib setup "$HOME/haxelib"

inst() {
  echo ">> haxelib install $*"
  haxelib install "$@" --quiet || haxelib install "$@"
}

# ordem importa: hxcpp, lime e openfl ANTES do flixel (para ele não puxar versões novas)
inst hxcpp "$HXCPP_VERSION"
inst lime "$LIME_VERSION"
inst openfl "$OPENFL_VERSION"
inst flixel "$FLIXEL_VERSION"
inst flixel-addons "$FLIXEL_ADDONS_VERSION"
inst flixel-ui "$FLIXEL_UI_VERSION"
inst hscript "$HSCRIPT_VERSION"
inst actuate "$ACTUATE_VERSION"
inst newgrounds "$NEWGROUNDS_VERSION" || inst newgrounds || true

if [ "${ENABLE_LUA:-0}" = "1" ]; then
  haxelib git linc_luajit https://github.com/nebulazorua/linc_luajit.git || true
fi

# garante que as versões escolhidas são as ativas
haxelib set hxcpp "$HXCPP_VERSION"
haxelib set lime "$LIME_VERSION"
haxelib set openfl "$OPENFL_VERSION"
haxelib set flixel "$FLIXEL_VERSION"
haxelib set flixel-addons "$FLIXEL_ADDONS_VERSION"
haxelib set flixel-ui "$FLIXEL_UI_VERSION"
haxelib set hscript "$HSCRIPT_VERSION"
haxelib set actuate "$ACTUATE_VERSION"

echo "== Bibliotecas instaladas =="
haxelib list
