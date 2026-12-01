#!/usr/bin/env bash
# Confere se o repositório tem o que o build precisa e cria o que for opcional.
set -euo pipefail

echo "== Conferindo arquivos do projeto =="
fail=0
for d in assets/preload assets/shared assets/songs; do
  if [ ! -d "$d" ]; then
    echo "::error::A pasta '$d' não está no repositório. Suba a pasta 'assets' completa do mod (imagens, músicas, dados) antes de compilar."
    fail=1
  fi
done
[ "$fail" = "1" ] && exit 1

for d in assets/ChallengeWeek assets/sm; do
  if [ ! -d "$d" ]; then
    echo "::warning::'$d' não existe no repositório. Criando pasta vazia (se o mod usa essa pasta, suba os arquivos dela)."
    mkdir -p "$d"
  fi
done

for f in assets/shared/images/mobile/backButton.png assets/shared/images/mobile/pauseButton.png; do
  [ -f "$f" ] || echo "::warning::$f não encontrado (o botão será desenhado por código)."
done

echo "== Ícones =="
python3 - << 'PY'
import os, subprocess, sys
try:
    from PIL import Image, ImageDraw
except ImportError:
    subprocess.check_call([sys.executable, '-m', 'pip', 'install', '--quiet', 'pillow'])
    from PIL import Image, ImageDraw
os.makedirs('art', exist_ok=True)
base = 'art/iconOG.png'
if not os.path.exists(base):
    im = Image.new('RGBA', (512, 512), (60, 20, 110, 255))
    d = ImageDraw.Draw(im)
    d.rectangle([40, 40, 472, 472], outline=(255, 255, 255, 255), width=14)
    d.text((200, 245), 'VS ZARDY', fill=(255, 255, 255, 255))
    im.save(base)
    print('ícone padrão criado:', base)
src = Image.open(base).convert('RGBA')
for s in (8, 16, 32, 64, 128, 256, 512):
    p = 'art/icon%d.png' % s
    if not os.path.exists(p):
        src.resize((s, s)).save(p)
        print('ícone criado:', p)
print('ícones ok')
PY
echo "== Projeto ok =="
