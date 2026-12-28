# Check the exported project or the archived app. Never patch a failed export.
import os, plistlib, re, sys
from pathlib import Path
from add_ads import PLUGIN, SAMPLE, TEST, inputs, require

MARKER = 'AD0000000000000000000001'
PACKAGES = {'mobile-ads': '13.9.0', 'user-messaging-platform': '3.1.0'}


def check(stage, env):
    require(stage in ('export', 'app'), 'Expected export or app')
    ads, app, unit, privacy, selftest = inputs(env)
    enabled = ads != 'off'
    project = Path('project.godot').read_text('utf-8')
    for key, value in [('ads_mode', '"' + ads + '"'), ('ads_interstitial', '"' + unit + '"'),
                       ('ads_selftest', str(selftest).lower())]:
        require(re.findall(r'(?m)^' + key + r'\s*=(.*)$', project) == [value], 'Wrong ' + key)
    require((PLUGIN in project) == enabled, 'Wrong plugin state')
    if not enabled:
        require('[admob]' not in project and 'addons/admob/' not in project, 'Unexpected plugin settings')
    if ads != 'test':
        require(TEST not in project, 'Unexpected test publisher')
    for publisher in re.findall(r'ca-app-pub-([0-9]+)', project):
        require(enabled and publisher == (TEST if ads == 'test' else app[11:27]), 'Wrong publisher')
    if stage == 'export':
        for name in ('import', 'export'):
            log = Path('build/logs', name + '.log').read_text('utf-8')
            require(not re.search(r'Downloading|AdMob Error|Version mismatch|binary not found', log, re.I),
                    'AdMob error in ' + name + ' log')
        root = Path('build/ios')
        pbx = (root / 'Pofuduk.xcodeproj/project.pbxproj').read_text('utf-8')
        package = root / 'admob_spm'
        require((MARKER in pbx) == enabled and package.exists() == enabled, 'Wrong SPM patch')
        if enabled:
            swift = (package / 'Package.swift').read_text('utf-8')
            dependencies = re.findall(r'\.package\(url: "[^"]*/swift-package-manager-google-'
                                      r'([a-z-]+)\.git", exact: "([^"]+)"\)', swift)
            require(sorted(dependencies) == sorted(PACKAGES.items()) and swift.count('.package(') == 2,
                    'Wrong Swift package versions')
        else:
            require('admob' not in pbx.lower(), 'Unexpected AdMob reference')
        path = root / 'Pofuduk/Pofuduk-Info.plist'
    else:
        root = Path('build/Pofuduk.xcarchive/Products/Applications/Pofuduk.app')
        path = root / 'Info.plist'
        for manifest in sorted(root.rglob('PrivacyInfo.xcprivacy')):
            print(manifest)
    info = plistlib.loads(path.read_bytes())
    require('NSUserTrackingUsageDescription' not in info, 'Tracking permission found')
    if enabled:
        require(info.get('GADApplicationIdentifier') == (app or SAMPLE), 'Wrong app id')
        items = info.get('SKAdNetworkItems', [])
        require(isinstance(items, list) and len(items) >= 50, 'Missing SKAdNetworkItems')
    else:
        require('GADApplicationIdentifier' not in info and 'SKAdNetworkItems' not in info,
                'Unexpected ads in plist')


if __name__ == '__main__':
    try:
        check(sys.argv[1], os.environ)
    except (ValueError, OSError) as error:
        sys.exit(str(error))
