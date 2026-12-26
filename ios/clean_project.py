# Tidies the Xcode project that Godot wrote. Run after every iOS export, on Windows or on the Mac:
#   python3 ios/clean_project.py            (the project is in build/ios)
#   python3 ios/clean_project.py <folder>   (somewhere else)
# Godot always writes the camera and photo library texts, empty when unused. An empty text is worse
# than none, and nothing in the engine library needs these two. Also removes unused visionOS parts.
import glob, os, plistlib, re, shutil, sys

folder = sys.argv[1] if len(sys.argv) > 1 else 'build/ios'
path = glob.glob(os.path.join(folder, '*', '*-Info.plist'))[0]
text = open(path, encoding='utf-8').read()
text = re.sub(r'\s*<key>NS(?:Camera|PhotoLibrary)UsageDescription</key>\s*<string>\s*</string>', '', text)
open(path, 'w', encoding='utf-8', newline='\n').write(text)
for part in glob.glob(os.path.join(folder, '*visionos*')):
    shutil.rmtree(part)
info = plistlib.load(open(path, 'rb'))
print('permission texts left:', [k for k in info if k.endswith('UsageDescription')])
for name in glob.glob(os.path.join(folder, '*.xcodeproj', 'project.pbxproj')) + [path]:
    if 'CHANGEME' in open(name, encoding='utf-8').read():
        print('NOT READY: placeholder CHANGEME still in', name)
