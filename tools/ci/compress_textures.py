#!/usr/bin/env python3
"""
Comprime texturas PNG -> ASTC. Roda SÓ no GitHub Actions, dentro do workspace do runner
(nada disso é commitado: o repositório continua só com os PNG originais).

  compress_textures.py compress   gera .astc ao lado dos PNG (e, se ASTC_KEEP_PNG=0, move os PNG para out/png_backup)
  compress_textures.py restore    desfaz: apaga os .astc e devolve os PNG

Configuração por variáveis de ambiente (vêm de tools/build.env):
  ASTC_QUALITY     fastest | fast | medium | thorough          (padrão: fast)
  ASTC_BLOCK_BIG   bloco das imagens grandes                   (padrão: 6x6  = 3,56 bits/pixel)
  ASTC_BLOCK_SMALL bloco das imagens até ASTC_SMALL_MAX_DIM px (padrão: 4x4  = 8 bits/pixel, mais nítido)
  ASTC_MIN_BYTES   PNG menores que isso ficam como PNG         (padrão: 30000)
  ASTC_MAX_RATIO   se (ASTC dentro do APK) > (PNG * razão), mantém o PNG (padrão: 3.0)
  ASTC_KEEP_PNG    1 = mantém o PNG como segurança (padrão), 0 = remove o PNG do APK
"""
import concurrent.futures
import json
import math
import os
import shutil
import struct
import subprocess
import sys
import zlib

ROOT = 'assets'
ASTCENC = os.path.join('tools', 'astc', 'astcenc-sse2')
EXCLUDES_FILE = os.path.join('tools', 'astc-excludes.txt')
BACKUP_DIR = os.path.join('out', 'png_backup')
MANIFEST = os.path.join('out', 'astc_manifest.json')


def env(name, default):
    v = os.environ.get(name, '')
    return v if v != '' else default


QUALITY = env('ASTC_QUALITY', 'fast')
BLOCK_BIG = env('ASTC_BLOCK_BIG', '6x6')
BLOCK_SMALL = env('ASTC_BLOCK_SMALL', '4x4')
SMALL_MAX_DIM = int(env('ASTC_SMALL_MAX_DIM', '1024'))
MIN_BYTES = int(env('ASTC_MIN_BYTES', '30000'))
MAX_RATIO = float(env('ASTC_MAX_RATIO', '3.0'))
KEEP_PNG = env('ASTC_KEEP_PNG', '1') == '1'


def png_size(path):
    with open(path, 'rb') as f:
        head = f.read(24)
    if len(head) < 24 or head[:8] != b'\x89PNG\r\n\x1a\n':
        return None
    return struct.unpack('>II', head[16:24])


def load_excludes():
    out = []
    if os.path.exists(EXCLUDES_FILE):
        for line in open(EXCLUDES_FILE, encoding='utf-8'):
            line = line.strip().replace('\\', '/')
            if line and not line.startswith('#'):
                out.append(line)
    return out


def valid_astc(path, w, h, block):
    bx, by = (int(x) for x in block.split('x'))
    with open(path, 'rb') as f:
        data = f.read()
    if len(data) < 16 or struct.unpack('<I', data[:4])[0] != 0x5CA1AB13:
        return None
    if (data[4], data[5], data[6]) != (bx, by, 1):
        return None
    aw = data[7] | data[8] << 8 | data[9] << 16
    ah = data[10] | data[11] << 8 | data[12] << 16
    if (aw, ah) != (w, h):
        return None
    if len(data) != 16 + math.ceil(w / bx) * math.ceil(h / by) * 16:
        return None
    return data


def encode(job):
    src, dst, block = job
    cmd = [ASTCENC, '-cl', src, dst, block, '-' + QUALITY, '-pp-premultiply', '-j', '1', '-silent']
    try:
        r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        return job, r.returncode == 0 and os.path.exists(dst), (r.stderr or r.stdout or '').strip()[:200]
    except Exception as e:  # noqa
        return job, False, str(e)


def summary_write(text):
    path = os.environ.get('GITHUB_STEP_SUMMARY')
    if path:
        with open(path, 'a', encoding='utf-8') as f:
            f.write(text + '\n')


def mb(n):
    return '%.1f MB' % (n / 1048576.0)


def compress():
    if not os.path.exists(ASTCENC):
        print('::error::%s não encontrado' % ASTCENC)
        return 1
    try:
        os.chmod(ASTCENC, 0o755)
    except OSError:
        pass
    v = subprocess.run([ASTCENC, '-version'], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print((v.stdout or '').strip().splitlines()[0] if v.stdout else 'astcenc: sem saída de versão')
    if v.returncode not in (0, 1):
        print('::error::o astcenc não executa neste sistema')
        return 1

    excludes = load_excludes()
    candidates, skipped = [], {'pequeno': 0, 'excluído': 0, 'não é PNG válido': 0}
    for dirpath, _, files in os.walk(ROOT):
        for name in files:
            if not name.lower().endswith('.png'):
                continue
            path = os.path.join(dirpath, name).replace('\\', '/')
            if '/images/' not in path:
                continue
            if any(path.startswith(e) for e in excludes):
                skipped['excluído'] += 1
                continue
            size = os.path.getsize(path)
            if size < MIN_BYTES:
                skipped['pequeno'] += 1
                continue
            dims = png_size(path)
            if dims is None:
                skipped['não é PNG válido'] += 1
                continue
            block = BLOCK_SMALL if max(dims) <= SMALL_MAX_DIM else BLOCK_BIG
            candidates.append((path, path[:-4] + '.astc', block, dims, size))

    print('Candidatas: %d PNG  | qualidade=%s  grande=%s  pequena=%s  mínimo=%d bytes' %
          (len(candidates), QUALITY, BLOCK_BIG, BLOCK_SMALL, MIN_BYTES))
    if not candidates:
        summary_write('## Texturas ASTC\n\nNenhuma imagem candidata encontrada em `assets/**/images/`.')
        return 0

    workers = max(1, os.cpu_count() or 1)
    done_ok, failed, too_big = [], [], []
    tot_png = tot_astc = tot_apk = 0
    jobs = [(c[0], c[1], c[2]) for c in candidates]
    meta = {c[0]: c for c in candidates}
    with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as ex:
        for i, (job, ok, err) in enumerate(ex.map(encode, jobs), 1):
            src, dst, block = job
            _, _, _, (w, h), psize = meta[src]
            if i % 25 == 0 or i == len(jobs):
                print('  ... %d/%d' % (i, len(jobs)), flush=True)
            if not ok:
                failed.append((src, err))
                continue
            data = valid_astc(dst, w, h, block)
            if data is None:
                failed.append((src, 'arquivo .astc inválido'))
                os.remove(dst)
                continue
            est = len(zlib.compress(data, 6))  # aproximação do tamanho dentro do APK (que é um zip)
            if est > psize * MAX_RATIO:
                too_big.append((src, psize, est))
                os.remove(dst)
                continue
            done_ok.append((src, dst))
            tot_png += psize
            tot_astc += len(data)
            tot_apk += est

    removed = []
    if not KEEP_PNG:
        for src, _ in done_ok:
            bak = os.path.join(BACKUP_DIR, src)
            os.makedirs(os.path.dirname(bak), exist_ok=True)
            shutil.move(src, bak)
            removed.append(src)

    os.makedirs('out', exist_ok=True)
    with open(MANIFEST, 'w', encoding='utf-8') as f:
        json.dump({'astc': [d for _, d in done_ok], 'removed_png': removed}, f)

    lines = [
        '## Texturas ASTC',
        '',
        '| | |',
        '|---|---|',
        '| Imagens convertidas | %d de %d |' % (len(done_ok), len(candidates)),
        '| PNG originais (dessas imagens) | %s |' % mb(tot_png),
        '| ASTC bruto (o que a GPU guarda) | %s |' % mb(tot_astc),
        '| ASTC dentro do APK (estimado, zip) | %s |' % mb(tot_apk),
        '| PNG mantidos no APK | %s |' % ('sim (ASTC_KEEP_PNG=1)' if KEEP_PNG else 'não (ASTC_KEEP_PNG=0)'),
        '| Ignoradas | %s |' % ', '.join('%d %s' % (v, k) for k, v in skipped.items()),
        '| Mantidas em PNG por ficarem grandes demais | %d |' % len(too_big),
        '| Falhas na conversão (mantidas em PNG) | %d |' % len(failed),
    ]
    if failed:
        lines += ['', 'Primeiras falhas:', '```'] + ['%s: %s' % f for f in failed[:8]] + ['```']
    text = '\n'.join(lines)
    print(text)
    summary_write(text)
    return 0


def restore():
    if os.path.exists(MANIFEST):
        m = json.load(open(MANIFEST, encoding='utf-8'))
        for d in m.get('astc', []):
            if os.path.exists(d):
                os.remove(d)
        for src in m.get('removed_png', []):
            bak = os.path.join(BACKUP_DIR, src)
            if os.path.exists(bak):
                os.makedirs(os.path.dirname(src), exist_ok=True)
                shutil.move(bak, src)
        print('ASTC desfeito: %d .astc removidos, %d PNG devolvidos' % (len(m.get('astc', [])), len(m.get('removed_png', []))))
    return 0


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'compress'
    sys.exit(compress() if cmd == 'compress' else restore() if cmd == 'restore' else 2)
