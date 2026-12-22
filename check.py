"""Compare our app with the port's own release, and look for missing pieces."""
import glob, os, plistlib, re, subprocess
def run(*a): return subprocess.run(a, capture_output=True, text=True).stdout
def load(root):
    app = glob.glob(f"{root}/Payload/*.app")[0]
    files = {os.path.relpath(os.path.join(d, f), app): os.path.getsize(os.path.join(d, f)) for d, _, fs in os.walk(app) for f in fs}
    return app, files, plistlib.load(open(app + "/Info.plist", "rb"))
A = {k: load(k) for k in ("ours", "port")}
for k, (app, files, info) in A.items():
    print(f"== {k}: {len(files)} files, {sum(files.values())//2**20} MB")
    for key in ("CFBundleIdentifier", "CFBundleShortVersionString", "MinimumOSVersion", "UIDeviceFamily", "UIRequiredDeviceCapabilities", "UISupportedInterfaceOrientations", "UISupportedInterfaceOrientations~iphone", "UISupportedInterfaceOrientations~ipad", "CFBundleIcons", "DTXcode", "UIMainStoryboardFile", "UILaunchStoryboardName"):
        print("  ", key, "=", info.get(key))
o, p = set(A["ours"][1]), set(A["port"][1])
for name, s in (("only in the port's release", p - o), ("only in ours", o - p)):
    s = sorted(f for f in s if "__pycache__" not in f and "_CodeSignature" not in f)
    print(f"== {name}: {len(s)}"); print("\n".join("   " + f for f in s[:40]))
for k, (app, files, info) in A.items():
    c = [f for f in files if f.endswith(".pyc")]; heads = {open(os.path.join(app, f), "rb").read(8).hex() for f in c}
    print(f"== {k}: {len(c)} compiled Python files, headers {heads}")
big = [(f, A["ours"][1][f], A["port"][1][f]) for f in o & p if abs(A["ours"][1][f] - A["port"][1][f]) > 200000]
print("== size differs by over 200 KB"); [print("  ", *b) for b in sorted(big)[:30]]
for k, (app, files, info) in A.items():
    exe = os.path.join(app, info["CFBundleExecutable"]); missing = set(); n = 0; plats = {}
    names = set(files)
    for f in files:
        path = os.path.join(app, f)
        if open(path, "rb").read(4) != b"\xcf\xfa\xed\xfe": continue
        n += 1
        h = run("llvm-objdump", "--macho", "--private-headers", path)
        m = re.search(r"cmd LC_BUILD_VERSION.*?platform (\S+).*?minos (\S+)", h, re.S)
        plats.setdefault(m.groups() if m else ("none",), []).append(f)
        for d in run("llvm-objdump", "--macho", "--dylibs-used", path).splitlines()[1:]:
            d = d.strip().split(" (")[0]
            if d.startswith(("/usr/lib/", "/System/")) or not d: continue
            t = d.split("/", 1)[1] if d.startswith("@") else d
            if not any(x == t or x.endswith("/" + t) for x in names): missing.add((f, d))
    print(f"== {k}: {n} binaries, executable {files[info['CFBundleExecutable']]//2**20} MB; platforms", {a: len(b) for a, b in plats.items()})
    print("   missing libraries:", sorted(missing) or "none")
    dis = subprocess.Popen(["llvm-objdump", "-d", "--mattr=+all", "--no-show-raw-insn", exe], stdout=subprocess.PIPE, text=True)
    c = {}; fn = ""
    for l in dis.stdout:
        if l.endswith(">:\n"): fn = l.split("<", 1)[1][:-3]; continue
        q = re.match(r"\s*[0-9a-f]+:\s+(smin|smax|umin|umax|abs|cnt|ctz)\s+[wx]\d", l) or re.match(r"\s*[0-9a-f]+:\s+(usdot|sudot|smmla|ummla|usmmla|bfdot|bfmmla|smstart)\b", l)
        if q: c.setdefault(q[1], []).append(fn)
    print("   instructions an M1 lacks:", {a: (len(b), sorted(set(b))[:4]) for a, b in c.items()} or "none")
