# Prepare the checkout on the Mac runner. Validate before downloading anything.
import hashlib, json, os, re, stat, sys, zipfile
from pathlib import Path

TEST = '3940256099942544'
SAMPLE = 'ca-app-pub-' + TEST + '~1458002511'
PLUGIN = 'res://addons/admob/plugin.cfg'
ARCHIVES = {
    'poing-godot-admob-v5.1.0.zip': '8c53ff52719edf6a81cc7d32a9cdaad2d9e11693c85faca25008a1c19355726f',
    'ios-template-v4.7.2.zip': '6e7f1c807761f9c0ad45d335ac4c74acd4bba7a31f9e1c7cd16a5220010cce71',
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def inputs(env):
    mode, ads = env['MODE'], env['ADS']
    store = env.get('STORE_BUILD')
    require(mode in ('check', 'release') and ads in ('off', 'test', 'live'), 'Invalid build mode')
    if mode == 'release':
        require(store in ('true', 'false'), 'Choose store_build')
        require(ads in ('off', 'live' if store == 'true' else 'test'), 'Wrong ads for store_build')
    else:
        require(ads != 'live', 'Live ads require release')
    privacy = env.get('PRIVACY_URL', '').strip()
    require(privacy or mode != 'release', 'Missing PRIVACY_URL')
    require(not privacy or re.fullmatch(r'https://[A-Za-z0-9.-]+(?:/[A-Za-z0-9._~/%?#=&+-]*)?', privacy),
            'Invalid PRIVACY_URL')
    app = unit = ''
    if ads == 'live':
        app = env.get('ADMOB_APP_ID', '')
        unit = env.get('ADMOB_INTERSTITIAL_ID', '')
        require(re.fullmatch(r'ca-app-pub-[0-9]{16}~[0-9]{10}', app) and
                re.fullmatch(r'ca-app-pub-[0-9]{16}/[0-9]{10}', unit), 'Invalid AdMob ids')
        require(app[:27] == unit[:27] and TEST not in app + unit, 'Invalid AdMob publisher')
    return ads, app, unit, privacy, mode == 'check' and ads == 'test'


def configure(project, presets, settings):
    ads, app, unit, privacy, selftest = settings
    sections = {
        'pofuduk': {'ads_mode': json.dumps(ads), 'ads_interstitial': json.dumps(unit),
                    'ads_selftest': json.dumps(selftest), 'privacy_url': json.dumps(privacy)}
    }
    if ads != 'off':
        sections['editor_plugins'] = {'enabled': 'PackedStringArray("%s")' % PLUGIN}
        sections['admob'] = {'general/ios/enabled': 'true', 'general/android/enabled': 'false'}
        if app:
            sections['admob']['general/ios/app_id'] = json.dumps(app)
            # The editor also saves the disabled platform's sample id.
            sections['admob']['general/android/app_id'] = json.dumps(app)
        filters = ['addons/admob/' + name + '/*' for name in
                   ('assets', 'internal/mock', 'internal/editor', 'internal/translations', 'android')]
        parts = re.split(r'(?m)(?=^\[preset\.\d+\]$)', presets)
        ios = [i for i, part in enumerate(parts) if 'platform="iOS"' in part]
        require(len(ios) == 1, 'Expected one iOS preset')
        part = parts[ios[0]]
        match = re.search(r'(?m)^exclude_filter="([^"]*)"$', part)
        require(match, 'Missing exclude_filter')
        items = [s.strip() for s in match[1].split(',') if s.strip()]
        items.extend(s for s in filters if s not in items)
        parts[ios[0]] = part[:match.start(1)] + ', '.join(items) + part[match.end(1):]
        presets = ''.join(parts)
    for name, values in sections.items():
        header = '[' + name + ']'
        if header not in project.splitlines():
            project = project.rstrip() + '\n\n' + header + '\n'
        before, body = project.split(header + '\n', 1)
        block, *rest = re.split(r'(?m)(?=^\[)', body, maxsplit=1)
        for key, value in values.items():
            pattern = r'(?m)^' + re.escape(key) + r'\s*=[^\n]*'
            line = key + '=' + value
            block, count = re.subn(pattern, lambda m: line, block)
            require(count <= 1, 'Duplicate project setting')
            if not count:
                block = block.rstrip() + '\n' + line + '\n\n'
        project = before + header + '\n' + block + ''.join(rest)
    return project, presets


def members(path, digest, plugin):
    require(hashlib.sha256(path.read_bytes()).hexdigest() == digest, 'Wrong archive checksum')
    files = {}
    with zipfile.ZipFile(path) as archive:
        for item in archive.infolist():
            name = item.orig_filename
            require(not name.startswith('/') and not re.search(r'[\x00\\:]|\.\.', name)
                    and not stat.S_ISLNK(item.external_attr >> 16), 'Unsafe archive path')
            if item.is_dir():
                continue
            if plugin:
                prefix = 'poing-godot-admob/addons/admob/'
                if not name.startswith(prefix):
                    continue
                name = name[len(prefix):]
                if name.startswith(('skills/', 'csharp/', 'gdscript/sample/', 'docs/')):
                    continue
            elif name == 'package.gd' or name.startswith('ads/'):
                name = 'ios/bin/' + name
            else:
                continue
            require(name not in files and name and not name.startswith('/'), 'Invalid archive member')
            files[name] = archive.read(item)
    return files


def prepare(env):
    settings = inputs(env)
    project, presets = Path('project.godot'), Path('export_presets.cfg')
    text, cfg = configure(project.read_text('utf-8'), presets.read_text('utf-8'), settings)
    if settings[0] != 'off':
        root = Path('addons/admob')
        require(not root.exists() and not root.is_symlink() and not root.parent.is_symlink(),
                'Expected fresh checkout')
        files = {}
        for name, digest in ARCHIVES.items():
            files.update(members(Path.home() / 'admob-dl' / name, digest, name.startswith('poing-')))
        files['android/bin/package.gd'] = b'const VERSION := "5.1.0"\n'
        for name, data in files.items():
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            with path.open('xb') as output:
                output.write(data)
        presets.write_text(cfg, 'utf-8')
    project.write_text(text, 'utf-8')


if __name__ == '__main__':
    try:
        if sys.argv[1:] == ['validate']:
            inputs(os.environ)
        else:
            prepare(os.environ)
    except ValueError as error:
        sys.exit(str(error))
