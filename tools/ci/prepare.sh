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
# Gera ícones padrão (só os que faltarem) com Python puro: não depende de Pillow nem de internet.
python3 - << 'PY'
import os, struct, zlib

def make_png(size):
    border = max(2, size // 16)
    inner = size // 3
    lo, hi = (size - inner) // 2, (size + inner) // 2
    raw = bytearray()
    for y in range(size):
        raw.append(0)  # filtro "none"
        for x in range(size):
            if x < border or y < border or x >= size - border or y >= size - border:
                raw += b'\xff\xff\xff\xff'          # borda branca
            elif lo <= x < hi and lo <= y < hi:
                raw += b'\xff\x4d\xb8\xff'          # quadrado rosa no centro
            else:
                raw += b'\x3c\x14\x6e\xff'          # fundo roxo
    def chunk(tag, data):
        body = tag + data
        return struct.pack('>I', len(data)) + body + struct.pack('>I', zlib.crc32(body) & 0xffffffff)
    return (b'\x89PNG\r\n\x1a\n'
            + chunk(b'IHDR', struct.pack('>IIBBBBB', size, size, 8, 6, 0, 0, 0))
            + chunk(b'IDAT', zlib.compress(bytes(raw), 9))
            + chunk(b'IEND', b''))

os.makedirs('art', exist_ok=True)
for name, size in (('iconOG', 512), ('icon8', 8), ('icon16', 16), ('icon32', 32), ('icon64', 64),
                   ('icon128', 128), ('icon256', 256), ('icon512', 512)):
    path = 'art/%s.png' % name
    if not os.path.exists(path):
        with open(path, 'wb') as f:
            f.write(make_png(size))
        print('ícone criado:', path)
print('ícones ok')
PY
echo "== Projeto ok =="
