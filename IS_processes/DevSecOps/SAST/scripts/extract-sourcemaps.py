#!/usr/bin/env python3
"""Local extraction only. Never execute sources or follow symbolic links."""
import os, re, json, hashlib
from pathlib import Path
root = Path(os.environ['PROJECT']).resolve(strict=True)
out = Path(os.environ['EXTRACTED']).resolve(strict=True)
reports = Path(os.environ['REPORTS']).resolve(strict=True)
if root in (out, *out.parents) or root in (reports, *reports.parents):
    raise SystemExit('Output must be outside project')
if any(out.iterdir()):
    raise SystemExit('Extraction directory must be empty')
manifest, errors = [], []
total = 0
LIMIT = 512 * 1024 * 1024
for directory, dirs, files in os.walk(root, followlinks=False):
    dirs[:] = sorted(d for d in dirs if d not in ('node_modules', '.git') and not (Path(directory)/d).is_symlink())
    for filename in sorted(files):
        f = Path(directory)/filename
        if not filename.endswith('.js.map') or f.is_symlink():
            continue
        try:
            if f.stat().st_size > 64*1024*1024:
                raise ValueError('map exceeds 64 MiB')
            data = json.loads(f.read_text(encoding='utf-8'))
            if not isinstance(data, dict) or 'sections' in data:
                raise ValueError('unsupported map format')
            names, contents = data.get('sources'), data.get('sourcesContent')
            if not isinstance(names,list) or not isinstance(contents,list) or len(names)!=len(contents):
                raise ValueError('missing or mismatched sourcesContent')
            for name, content in zip(names, contents):
                if not isinstance(name,str) or not isinstance(content,str) or not content or 'node_modules' in name:
                    continue
                raw = content.encode('utf-8')
                if total + len(raw) > LIMIT:
                    raise ValueError('total extraction limit exceeded')
                base = re.sub(r'[^A-Za-z0-9_.-]', '_', Path(name).name)[:160] or 'source.js'
                target = out / f'{len(manifest)+1:06d}_{base}'
                with target.open('xb') as stream:
                    stream.write(raw)
                total += len(raw)
                manifest.append({'map':str(f.relative_to(root)), 'source':name, 'output':target.name, 'sha256':hashlib.sha256(raw).hexdigest()})
        except (OSError, ValueError, TypeError) as exc:
            errors.append({'map':str(f.relative_to(root)), 'error':type(exc).__name__, 'detail':str(exc)[:200]})
(reports/'source-map-manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding='utf-8')
(reports/'source-map-errors.json').write_text(json.dumps(errors,ensure_ascii=False,indent=2),encoding='utf-8')
print(f'Files: {len(manifest)}; unique SHA-256: {len({m["sha256"] for m in manifest})}; errors: {len(errors)}')
raise SystemExit(1 if errors else 0)
