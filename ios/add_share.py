import hashlib
import os
import plistlib
import re
import stat
import sys
import zipfile
from pathlib import Path

ARCHIVE = 'SharePlugin-iOS-v6.0.zip'
DIGEST = '20d88bcd2b249b29845e20172b18c1732df2f39c43211a8ea8e705e9366b40b0'
NOTICE = 'Lets you save a photo you took in the game.'
PREFIX = 'res/ios/plugins/'
ITEMS = ('SharePlugin.gdip', 'SharePlugin.release.xcframework', 'SharePlugin.debug.xcframework')


def require(condition, message):
    if not condition:
        raise ValueError(message)


def configure(cfg):
    header = '[preset.1.options]'
    key = 'privacy/photolibrary_usage_description'
    before, marker, options = cfg.partition(header + '\n')
    require(marker and cfg.count(header) == 1 and
            before.count('[preset.1]\n') == 1 and before.split('[preset.1]\n')[-1].startswith('\nname="iOS"\nplatform="iOS"\n')
            and not re.search(r'(?m)^\[', before.split('[preset.1]\n')[-1])
            and cfg.count('platform="iOS"') == 1 and 'plugins/SharePlugin' not in cfg
            and cfg.count(key) == 1 and re.search(r'(?m)^' + key + r'=""$', re.split(r'(?m)^\[', options)[0]),
            'Unexpected iOS preset')
    return before + marker + 'plugins/SharePlugin=true\n' + options.replace(key + '=""', key + '="' + NOTICE + '"')


def members(path):
    require(hashlib.sha256(path.read_bytes()).hexdigest() == DIGEST, 'Wrong archive checksum')
    files = {}
    with zipfile.ZipFile(path) as archive:
        for item in archive.infolist():
            name = item.orig_filename
            parts = name.rstrip('/').split('/')
            require(not re.search(r'[\\:\x00]', name) and not set(parts) & {'', '.', '..'}
                    and not stat.S_ISLNK(item.external_attr >> 16), 'Unsafe archive path')
            if item.is_dir() or not name.startswith(PREFIX):
                continue
            relative = name[len(PREFIX):]
            if relative == ITEMS[0] or relative.startswith(tuple(folder + '/' for folder in ITEMS[1:])):
                require(relative not in files, 'Duplicate file')
                files[relative] = archive.read(item)
    require(ITEMS[0] in files and all(any(f.startswith(folder + '/') for f in files)
                                     for folder in ITEMS[1:]), 'Incomplete plugin')
    return files


def prepare(env):
    if env.get('SHARE') != 'trial':
        return
    require(env.get('STORE_BUILD') != 'true', 'Trial sharing is unavailable for store builds')
    preset = Path('export_presets.cfg')
    root = Path('ios/plugins')
    require(not preset.is_symlink() and not root.parent.is_symlink() and not root.is_symlink()
            and not any((root / item).exists() or (root / item).is_symlink() for item in ITEMS),
            'Expected fresh checkout')
    cfg = configure(preset.read_text('utf-8'))
    files = members(Path.home() / 'share-dl' / ARCHIVE)
    for name, data in files.items():
        path = root / name
        require(path.resolve().is_relative_to(root.resolve()), 'Unsafe destination')
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open('xb') as output:
            output.write(data)
    preset.write_text(cfg, 'utf-8')


def add_only(path):
    info = plistlib.loads(path.read_bytes())
    key = 'NSPhotoLibraryAddUsageDescription'
    require(info.pop('NSPhotoLibraryUsageDescription', None) == NOTICE and key not in info,
            'Unexpected photo usage description')
    info[key] = NOTICE
    path.write_bytes(plistlib.dumps(info, sort_keys=False))


if __name__ == '__main__':
    try:
        if os.environ.get('SHARE') == 'trial' and sys.argv[1:] == ['plist']:
            add_only(Path('build/ios/Pofuduk/Pofuduk-Info.plist'))
        else:
            prepare(os.environ)
    except ValueError as error:
        sys.exit(str(error))
