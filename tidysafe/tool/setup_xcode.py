"""Thêm các file Swift và target TidyWidget vào project Xcode (đã chạy một lần, giữ lại để tham khảo).
Chạy từ thư mục tidysafe: python tool/setup_xcode.py"""
import re

P = 'ios/Runner.xcodeproj/project.pbxproj'
s = open(P, encoding='utf8').read().replace('\r\n', '\n')
assert 'TidyWidget' not in s, 'đã thêm rồi'
n = 0


def uid():
    global n
    n += 1
    return f'71D75AFE{n:016X}'


def add(section, text):
    """Chèn vào cuối một mục, tạo mục nếu chưa có."""
    global s
    end = f'/* End {section} section */'
    if end not in s:
        mark = '/* Begin PBXFileReference section */'
        s = s.replace(mark, f'/* Begin {section} section */\n{end}\n\n{mark}', 1)
    s = s.replace(end, text + end, 1)


def into(anchor, line):
    """Chèn một dòng ngay sau chỗ khớp."""
    global s
    m = re.search(anchor, s, re.S)
    assert m, anchor
    s = s[:m.end()] + line + s[m.end():]


RUNNER = '97C146ED1CF9000F007C117D'
RUNNER_GROUP = r'97C146F01CF9000F007C117D /\* Runner \*/ = \{\s*isa = PBXGroup;\s*children = \(\n'
target = re.search(RUNNER + r' /\* Runner \*/ = \{.*?\n\t\t\};', s, re.S).group(0)
phase = lambda name: re.search(r'(\w{24}) /\* %s \*/' % name, target).group(1)

# File Swift và khai báo quyền riêng tư của app chính
for f in ['DeviceChannel', 'FileTools', 'PhotoTools', 'VideoTools', 'ContactTools', 'CalendarTools']:
    ref, build = uid(), uid()
    f += '.swift'
    add('PBXFileReference', f'\t\t{ref} /* {f} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {f}; sourceTree = "<group>"; }};\n')
    add('PBXBuildFile', f'\t\t{build} /* {f} in Sources */ = {{isa = PBXBuildFile; fileRef = {ref} /* {f} */; }};\n')
    into(RUNNER_GROUP, f'\t\t\t\t{ref} /* {f} */,\n')
    into(phase('Sources') + r' /\* Sources \*/ = \{.*?files = \(\n', f'\t\t\t\t{build} /* {f} in Sources */,\n')

PRIV = 'PrivacyInfo.xcprivacy'
ref, build = uid(), uid()
add('PBXFileReference', f'\t\t{ref} /* {PRIV} */ = {{isa = PBXFileReference; lastKnownFileType = text.xml; path = {PRIV}; sourceTree = "<group>"; }};\n')
add('PBXBuildFile', f'\t\t{build} /* {PRIV} in Resources */ = {{isa = PBXBuildFile; fileRef = {ref} /* {PRIV} */; }};\n')
into(RUNNER_GROUP, f'\t\t\t\t{ref} /* {PRIV} */,\n')
into(phase('Resources') + r' /\* Resources \*/ = \{.*?files = \(\n', f'\t\t\t\t{build} /* {PRIV} in Resources */,\n')

# Target widget
swift, swift_b, priv, priv_b, plist, product, embed_b = (uid() for _ in range(7))
group, tgt, src, res, fw, embed, proxy, dep, conf_list = (uid() for _ in range(9))
W = 'TidyWidget'
add('PBXFileReference',
    f'\t\t{swift} /* {W}.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {W}.swift; sourceTree = "<group>"; }};\n'
    f'\t\t{priv} /* {PRIV} */ = {{isa = PBXFileReference; lastKnownFileType = text.xml; path = {PRIV}; sourceTree = "<group>"; }};\n'
    f'\t\t{plist} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; }};\n'
    f'\t\t{product} /* {W}.appex */ = {{isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = {W}.appex; sourceTree = BUILT_PRODUCTS_DIR; }};\n')
add('PBXBuildFile',
    f'\t\t{swift_b} /* {W}.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {swift} /* {W}.swift */; }};\n'
    f'\t\t{priv_b} /* {PRIV} in Resources */ = {{isa = PBXBuildFile; fileRef = {priv} /* {PRIV} */; }};\n'
    f'\t\t{embed_b} /* {W}.appex in Embed Foundation Extensions */ = {{isa = PBXBuildFile; fileRef = {product} /* {W}.appex */; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};\n')
add('PBXGroup', f'''\t\t{group} /* {W} */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\t{swift} /* {W}.swift */,
\t\t\t\t{priv} /* {PRIV} */,
\t\t\t\t{plist} /* Info.plist */,
\t\t\t);
\t\t\tpath = {W};
\t\t\tsourceTree = "<group>";
\t\t}};
''')
into(r'97C146E51CF9000F007C117D = \{\s*isa = PBXGroup;\s*children = \(\n', f'\t\t\t\t{group} /* {W} */,\n')
into(r'97C146EF1CF9000F007C117D /\* Products \*/ = \{\s*isa = PBXGroup;\s*children = \(\n', f'\t\t\t\t{product} /* {W}.appex */,\n')


def build_phase(kind, id_, name, files):
    add(kind, f'''\t\t{id_} /* {name} */ = {{
\t\t\tisa = {kind};
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
{files}\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
''')


build_phase('PBXSourcesBuildPhase', src, 'Sources', f'\t\t\t\t{swift_b} /* {W}.swift in Sources */,\n')
build_phase('PBXResourcesBuildPhase', res, 'Resources', f'\t\t\t\t{priv_b} /* {PRIV} in Resources */,\n')
build_phase('PBXFrameworksBuildPhase', fw, 'Frameworks', '')
add('PBXCopyFilesBuildPhase', f'''\t\t{embed} /* Embed Foundation Extensions */ = {{
\t\t\tisa = PBXCopyFilesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tdstPath = "";
\t\t\tdstSubfolderSpec = 13;
\t\t\tfiles = (
\t\t\t\t{embed_b} /* {W}.appex in Embed Foundation Extensions */,
\t\t\t);
\t\t\tname = "Embed Foundation Extensions";
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t}};
''')
add('PBXContainerItemProxy', f'''\t\t{proxy} /* PBXContainerItemProxy */ = {{
\t\t\tisa = PBXContainerItemProxy;
\t\t\tcontainerPortal = 97C146E61CF9000F007C117D /* Project object */;
\t\t\tproxyType = 1;
\t\t\tremoteGlobalIDString = {tgt};
\t\t\tremoteInfo = {W};
\t\t}};
''')
add('PBXTargetDependency', f'''\t\t{dep} /* PBXTargetDependency */ = {{
\t\t\tisa = PBXTargetDependency;
\t\t\ttarget = {tgt} /* {W} */;
\t\t\ttargetProxy = {proxy} /* PBXContainerItemProxy */;
\t\t}};
''')
add('PBXNativeTarget', f'''\t\t{tgt} /* {W} */ = {{
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = {conf_list} /* Build configuration list for PBXNativeTarget "{W}" */;
\t\t\tbuildPhases = (
\t\t\t\t{src} /* Sources */,
\t\t\t\t{fw} /* Frameworks */,
\t\t\t\t{res} /* Resources */,
\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
\t\t\t);
\t\t\tname = {W};
\t\t\tproductName = {W};
\t\t\tproductReference = {product} /* {W}.appex */;
\t\t\tproductType = "com.apple.product-type.app-extension";
\t\t}};
''')
into(r'targets = \(\n', f'\t\t\t\t{tgt} /* {W} */,\n')
into(RUNNER + r' /\* Runner \*/ = \{.*?dependencies = \(\n', f'\t\t\t\t{dep} /* PBXTargetDependency */,\n')
# Phải đứng trước "Thin Binary", nếu không Xcode báo lỗi vòng lặp khi build.
thin = phase('Thin Binary')
s = s.replace(f'\t\t\t\t{thin} /* Thin Binary */,\n', f'\t\t\t\t{embed} /* Embed Foundation Extensions */,\n\t\t\t\t{thin} /* Thin Binary */,\n', 1)

confs = []
for name in ['Debug', 'Release', 'Profile']:
    id_ = uid()
    confs.append(f'\t\t\t\t{id_} /* {name} */,\n')
    # Lấy số phiên bản từ Flutter để widget luôn trùng phiên bản với app.
    x = 'Debug' if name == 'Debug' else 'Release'
    base = re.search(r'(\w{24}) /\* %s.xcconfig \*/ = \{isa' % x, s).group(1)
    extra = '\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-Onone";\n' if name == 'Debug' else ''
    add('XCBuildConfiguration', f'''\t\t{id_} /* {name} */ = {{
\t\t\tisa = XCBuildConfiguration;
\t\t\tbaseConfigurationReference = {base} /* {x}.xcconfig */;
\t\t\tbuildSettings = {{
\t\t\t\tAPPLICATION_EXTENSION_API_ONLY = YES;
\t\t\t\tCODE_SIGN_STYLE = Automatic;
\t\t\t\tCURRENT_PROJECT_VERSION = "$(FLUTTER_BUILD_NUMBER)";
\t\t\t\tGENERATE_INFOPLIST_FILE = NO;
\t\t\t\tINFOPLIST_FILE = {W}/Info.plist;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 15.0;
\t\t\t\tLD_RUNPATH_SEARCH_PATHS = (
\t\t\t\t\t"$(inherited)",
\t\t\t\t\t"@executable_path/Frameworks",
\t\t\t\t\t"@executable_path/../../Frameworks",
\t\t\t\t);
\t\t\t\tMARKETING_VERSION = "$(FLUTTER_BUILD_NAME)";
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.honghoa.tidysafe.widget;
\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";
\t\t\t\tSKIP_INSTALL = YES;
{extra}\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";
\t\t\t}};
\t\t\tname = {name};
\t\t}};
''')
add('XCConfigurationList', f'''\t\t{conf_list} /* Build configuration list for PBXNativeTarget "{W}" */ = {{
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
{''.join(confs)}\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t}};
''')

# iOS 15 cho cả project, ký bằng cùng team với các app com.honghoa khác
s = re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [\d.]+;', 'IPHONEOS_DEPLOYMENT_TARGET = 15.0;', s)
s = re.sub(r'(\t\t\t\t)(PRODUCT_BUNDLE_IDENTIFIER = com\.honghoa\.tidysafe(?:\.widget)?;)', r'\1DEVELOPMENT_TEAM = 978LV4J99H;\n\1\2', s)
open(P, 'w', encoding='utf8', newline='\n').write(s)
