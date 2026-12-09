#!/usr/bin/env python3
"""GitHub Actions iş logundan E2E raporunu, metin dosyalarını ve ekran
görüntülerini geri çıkarır (scripts/ci/dump_results.sh'nin tersi).

Kullanım: extract_from_log.py <iş-logu.txt> <çıktı-klasörü>
Log:     gh api repos/<sahip>/<repo>/actions/jobs/<iş-id>/logs > log.txt
"""
import base64
import os
import re
import sys

TS = re.compile(r'^﻿?\d{4}-\d\d-\d\dT[\d:.]+Z ?')


def main(log_path, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    with open(log_path, encoding='utf-8', errors='replace') as f:
        lines = [TS.sub('', l.rstrip('\n')) for l in f]
    mode, name, buf = None, None, []
    saved = []
    for line in lines:
        if mode is None:
            if line.startswith('=====E2E_REPORT_BEGIN'):
                mode, name, buf = 'text', 'report.md', []
            elif line.startswith('=====E2E_TEXT_BEGIN '):
                mode, name, buf = 'text', line.split(' ', 1)[1].strip(), []
            elif line.startswith('=====E2E_FILE_BEGIN '):
                mode, name, buf = 'b64', line.split(' ', 1)[1].strip(), []
            continue
        if line.startswith('=====E2E_') and line.endswith('_END'):
            path = os.path.join(out_dir, os.path.basename(name))
            if mode == 'b64':
                with open(path, 'wb') as f:
                    f.write(base64.b64decode(''.join(buf)))
            else:
                with open(path, 'w', encoding='utf-8') as f:
                    f.write('\n'.join(buf) + '\n')
            saved.append(path)
            mode, name, buf = None, None, []
            continue
        buf.append(line.strip() if mode == 'b64' else line)
    for p in saved:
        print(p)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
