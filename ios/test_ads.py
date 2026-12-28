# python3 ios/test_ads.py [folder containing a/ and b/]
import hashlib, os, plistlib, re, sys, tempfile, zipfile
from pathlib import Path
from add_ads import ARCHIVES, SAMPLE, TEST, configure, inputs, members
from check_ads import MARKER, PACKAGES, check


def refuses(call, *args):
    try:
        call(*args)
    except (ValueError, FileNotFoundError):
        return
    raise AssertionError('Expected refusal')


def archives(folder):
    for sub, (name, digest) in zip('ab', ARCHIVES.items()):
        path = folder / sub / name
        plugin = sub == 'a'
        files = members(path, digest, plugin)
        refuses(members, path, '0' * 64, plugin)
        if plugin:
            assert 'plugin.cfg' in files
            assert not any(n.startswith(('skills/', 'csharp/', 'gdscript/sample/', 'docs/')) for n in files)
        else:
            assert 'ios/bin/package.gd' in files
            assert all(n.startswith('ios/bin/ads/') or n == 'ios/bin/package.gd' for n in files)
            assert any(n.endswith('.a') for n in files)
    path = Path('unsafe.zip')
    for name in ('../outside', '/absolute', 'ads/../file', 'C:/file', r'ads\file'):
        with zipfile.ZipFile(path, 'w') as archive:
            archive.writestr(name.replace(chr(92), '/'), '')
        if chr(92) in name:
            path.write_bytes(path.read_bytes().replace(b'ads/file', name.encode()))
        refuses(members, path, hashlib.sha256(path.read_bytes()).hexdigest(), False)


def builds(project, presets):
    app = 'ca-app-pub-' + '1' * 16 + '~' + '2' * 10
    unit = app.replace('~', '/')
    live = dict(MODE='release', ADS='live', STORE_BUILD='true', ADMOB_APP_ID=app,
                ADMOB_INTERSTITIAL_ID=unit, PRIVACY_URL='https://' + 'example' + '.invalid')
    for changes in (dict(MODE='check'), dict(STORE_BUILD='false'), dict(ADS='test'),
                    dict(STORE_BUILD=''), dict(PRIVACY_URL=''), dict(ADMOB_APP_ID=unit),
                    dict(ADMOB_INTERSTITIAL_ID=app), dict(ADMOB_APP_ID=SAMPLE),
                    dict(ADMOB_INTERSTITIAL_ID=SAMPLE.replace('~', '/')),
                    dict(ADMOB_INTERSTITIAL_ID=unit.replace('1', '3'))):
        refuses(inputs, dict(live, **changes))
    for key in ('ADMOB_APP_ID', 'ADMOB_INTERSTITIAL_ID'):
        refuses(inputs, dict(live, **{key: ''}))
    refuses(inputs, dict(live, ADMOB_APP_ID=SAMPLE, ADMOB_INTERSTITIAL_ID=SAMPLE.replace('~', '/')))
    root = Path('build/ios')
    pbx = root / 'Pofuduk.xcodeproj/project.pbxproj'
    swift = root / 'admob_spm/Package.swift'
    plists = [root / 'Pofuduk/Pofuduk-Info.plist',
              Path('build/Pofuduk.xcarchive/Products/Applications/Pofuduk.app/Info.plist')]
    logs = [Path('build/logs', name + '.log') for name in ('import', 'export')]
    for path in [pbx, *plists, *logs]:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text('')
    off = dict(live, ADS='off')
    text, cfg = configure(project, presets, inputs(off))
    Path('project.godot').write_text(text, 'utf-8')
    plists[0].write_bytes(plistlib.dumps({}))
    check('export', off)
    for log in logs:
        for error in ('Downloading', 'AdMob Error', 'Version mismatch', 'binary not found'):
            log.write_text(error)
            refuses(check, 'export', off)
        log.write_text('')
    for mode, store, ads in [('check', 'false', 'off'), ('release', 'true', 'off'),
                             ('release', 'false', 'off'), ('check', 'false', 'test'),
                             ('release', 'false', 'test'), ('release', 'true', 'live')]:
        env = dict(live, MODE=mode, STORE_BUILD=store, ADS=ads)
        settings = inputs(env)
        assert settings[-1] == (mode == 'check' and ads == 'test')
        for source in (project, re.sub(r'(?m)^(ads_mode|ads_interstitial|ads_selftest|privacy_url)=.*\n',
                                       '', project)):
            text, cfg = configure(source, presets, settings)
            text, cfg = configure(text, cfg, settings)
            for key in ('ads_mode', 'ads_interstitial', 'ads_selftest', 'privacy_url'):
                assert text.count(key + '=') == 1
            assert cfg.count('addons/admob/assets/*') == int(ads != 'off')
            assert cfg.split('[preset.1]')[0] == presets.split('[preset.1]')[0]
        path = Path('project.godot')
        path.write_text(text, 'utf-8')
        Path('export_presets.cfg').write_text(cfg, 'utf-8')
        info = {}
        if ads != 'off':
            info = dict(GADApplicationIdentifier=settings[1] or SAMPLE, SKAdNetworkItems=[{}] * 50)
            swift.parent.mkdir(exist_ok=True)
            manifest = '\n'.join('.package(url: "repo/swift-package-manager-google-%s.git", exact: "%s")'
                                 % pair for pair in PACKAGES.items())
            swift.write_text(manifest)
            pbx.write_text(MARKER)
        for stage, plist in zip(('export', 'app'), plists):
            plist.write_bytes(plistlib.dumps(info))
            check(stage, env)
            for bad in (dict(NSUserTrackingUsageDescription='x'), dict(SKAdNetworkItems=[{}] * 49),
                        dict(GADApplicationIdentifier=app if ads == 'test' else SAMPLE)):
                plist.write_bytes(plistlib.dumps(dict(info, **bad)))
                refuses(check, stage, env)
            plist.write_bytes(plistlib.dumps(info))
        path.write_text(text + '\nextra="' + (app if ads == 'test' else TEST) + '"\n', 'utf-8')
        refuses(check, 'export', env)
        path.write_text(text, 'utf-8')
        pbx.write_text(MARKER if ads == 'off' else '')
        refuses(check, 'export', env)
        pbx.write_text('')
        if ads != 'off':
            pbx.write_text(MARKER)
            for version in PACKAGES.values():
                swift.write_text(manifest.replace(version, '0.0.0'))
                refuses(check, 'export', env)
            swift.unlink()
            refuses(check, 'export', env)


if __name__ == '__main__':
    folder = Path(sys.argv[1] if len(sys.argv) > 1 else '../admob-indirilen').resolve()
    original = Path.cwd()
    with tempfile.TemporaryDirectory(dir=original) as tmp:
        try:
            os.chdir(tmp)
            archives(folder)
            for name in ('project.godot', 'export_presets.cfg'):
                Path(name).write_bytes((original / name).read_bytes())
            builds(Path('project.godot').read_text('utf-8'), Path('export_presets.cfg').read_text('utf-8'))
        finally:
            os.chdir(original)
    print('Ads checks passed')
