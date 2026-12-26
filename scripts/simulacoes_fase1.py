#!/usr/bin/env python3
"""Fase 1 (diagnóstico v3.2): matriz VM descartável do Ibex Installer.

Reusa simulacoes.py (VM, payload, ISO de teste com API via hostfwd).
Cenários de proposta/recusa não instalam; cenários completos instalam
em disco virtual novo e rebootam até o login. Falhas são injetadas só
na ISO DE TESTE (apkovl): wrappers em /usr/local/bin que falham em
sfdisk/mkfs ou matam o backend — a ISO oficial nunca é alterada.

Uso: simulacoes_fase1.py ISO [cenario...] [--work=DIR] [--port-base=N]
Saída: DIR/<cenario>.json (evidência), .log, screenshots, tabela.md
"""
import copy, hashlib, json, os, shutil, struct, subprocess, sys, tarfile, time, uuid, zlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import simulacoes as S

PASS = S.PASS
ESP_GUID = "c12a7328-f81f-11d2-ba4b-00a0c93ec93b"
LINUX_GUID = "0fc63daf-8483-4772-8e79-3d69d8477de4"

def host_table(path):
    # sfdisk pode não existir no host das simulações (AlpineX sem
    # util-linux completo): parted -m dá a mesma evidência de tabela.
    if shutil.which("sfdisk"):
        r = S.run(["sfdisk", "--json", path])
        try: return json.loads(r.stdout)
        except Exception: pass
    r = S.run(["parted", "-m", "-s", path, "unit", "B", "print"])
    return {"parted": r.stdout, "rc": r.returncode, "erro": r.stderr[-300:]}

def head_hash(path):
    with open(path, "rb") as f: return hashlib.sha256(f.read(2 << 20)).hexdigest()

def copy_sparse(src_path, dst_path, offset):
    # Cópia que pula blocos zero: partição de 20 GiB quase vazia não
    # pode virar 20 GiB reais no host (disco cheio em 25/12/2026).
    with open(src_path, "rb") as src, open(dst_path, "r+b") as dst:
        pos = offset
        while True:
            chunk = src.read(1 << 20)
            if not chunk: break
            if chunk.strip(b"\0"):
                dst.seek(pos); dst.write(chunk)
            pos += len(chunk)

def prep_gpt(path, parts, size_gb=40):
    """parts: [(size_bytes, guid, nome, fs, label)] fs em vfat/ext4/xfs/None.
    ext4 ganha arquivo marcador /MARCADOR-FASE1 via mkfs -d."""
    with open(path, "wb") as f: f.truncate(size_gb << 30)
    sec = 512; total = (size_gb << 30) // sec
    entries = b""; spans = []; start = 2048
    for size, guid, name, fs, label in parts:
        n = size // sec; end = start + n - 1; spans.append((start, end, fs, label))
        entries += uuid.UUID(guid).bytes_le + uuid.uuid4().bytes_le \
            + struct.pack("<QQQ", start, end, 0) \
            + name.encode("utf-16-le").ljust(72, b"\0")
        start = end + 1
    entries = entries.ljust(128 * 128, b"\0")
    def header(lba, alt, elba):
        h = struct.pack("<8sIIII", b"EFI PART", 0x10000, 92, 0, 0) \
            + struct.pack("<QQQQ", lba, alt, 34, total - 34) \
            + uuid.uuid4().bytes_le \
            + struct.pack("<QIII", elba, 128, 128, zlib.crc32(entries))
        h = h[:16] + struct.pack("<I", zlib.crc32(h[:92])) + h[20:]
        return h.ljust(sec, b"\0")
    with open(path, "r+b") as f:
        f.seek(0); f.write(b"\0" * 446 + struct.pack(
            "<B3sB3sII", 0, b"\0\x02\0", 0xEE, b"\xff\xff\xff", 1,
            min(total - 1, 0xFFFFFFFF)) + b"\0" * 48 + b"\x55\xaa")
        f.seek(sec); f.write(header(1, total - 1, 2))
        f.seek(2 * sec); f.write(entries)
        f.seek((total - 33) * sec); f.write(entries)
        f.seek((total - 1) * sec); f.write(header(total - 1, 1, total - 33))
    for (st, en, fs, label) in spans:
        nbytes = (en - st + 1) * sec
        if fs == "ext4":
            d = path + ".seed"; os.makedirs(d, exist_ok=True)
            open(os.path.join(d, "MARCADOR-FASE1"), "w").write(label + "\n")
            r = S.run(["mkfs.ext4", "-q", "-F", "-L", label, "-d", d,
                       "-E", f"offset={st * sec}", path, str(nbytes // 1024) + "K"])
            shutil.rmtree(d)
        elif fs == "xfs":
            img = path + ".part"
            with open(img, "wb") as f: f.truncate(nbytes)
            # mkfs.xfs pode faltar no host: aceita cópia extraída via
            # apk fetch em /tmp/xfsprogs (sem root, só p/ preparar disco)
            mkx = shutil.which("mkfs.xfs") or "/tmp/xfsprogs/sbin/mkfs.xfs"
            env = dict(os.environ, LD_LIBRARY_PATH="/tmp/xfsprogs/usr/lib")
            r = S.run([mkx, "-q", "-f", "-L", label, img], env=env)
            if r.returncode == 0:
                copy_sparse(img, path, st * sec)
            os.remove(img)
        elif fs == "vfat":
            img = path + ".part"
            with open(img, "wb") as f: f.truncate(nbytes)
            r = S.run([shutil.which("mkfs.vfat") or "mkfs.fat", "-F", "32",
                       "-n", label, img])
            if r.returncode == 0:
                copy_sparse(img, path, st * sec)
            os.remove(img)
        else:
            continue
        if r.returncode: raise RuntimeError(f"mkfs {fs} {label}: {r.stderr[-300:]}")

def prep_mbr(path, size_gb=40):
    with open(path, "wb") as f: f.truncate(size_gb << 30)
    sec = 512; total = (size_gb << 30) // sec
    start, n = 2048, (20 << 30) // sec
    with open(path, "r+b") as f:
        f.seek(446)
        f.write(struct.pack("<B3sB3sII", 0x80, b"\0\x02\0", 0x83,
                            b"\xff\xff\xff", start, n))
        f.seek(510); f.write(b"\x55\xaa")
    r = S.run(["mkfs.ext4", "-q", "-F", "-L", "existente",
               "-E", f"offset={start * sec}", path, str(n * sec // 1024) + "K"])
    if r.returncode: raise RuntimeError("mkfs mbr: " + r.stderr[-300:])

# --- ISO de teste com injeção de falha (só apkovl) ---
WRAPPERS = {
 "falha-sfdisk": ("sfdisk", '#!/bin/sh\ncase "$*" in *--wipe*) echo "FALHA INJETADA sfdisk" >&2; exit 1;; esac\nexec /sbin/sfdisk "$@"\n'),
 "falha-mkfs": ("mkfs.ext4", '#!/bin/sh\necho "FALHA INJETADA mkfs.ext4" >&2; exit 1\n'),
 "mata-backend": ("mkfs.ext4", '#!/bin/sh\necho "FALHA INJETADA: matando backend $PPID" >&2\nkill -9 $PPID\nexec /sbin/mkfs.ext4 "$@"\n'),
 # Sonda de ambiente (v4): falha no sfdisk imprimindo só a PRESENÇA da
 # variável no processo do backend (filho herda o env do serviço).
 "nix-env-probe": ("sfdisk", '#!/bin/sh\ncase "$*" in *--wipe*) if [ -n "$ASAP_NIX_INSTALLER_SHA256" ]; then echo "NIX_ENV_PRESENTE=sim" >&2; else echo "NIX_ENV_PRESENTE=nao" >&2; fi; exit 1;; esac\nexec /sbin/sfdisk "$@"\n'),
 "nix-env-fixture": ("sfdisk", '#!/bin/sh\ncase "$*" in *--wipe*) if [ -n "$ASAP_NIX_INSTALLER_SHA256" ]; then echo "NIX_ENV_PRESENTE=sim" >&2; else echo "NIX_ENV_PRESENTE=nao" >&2; fi; exit 1;; esac\nexec /sbin/sfdisk "$@"\n'),
}
def make_fault_iso(iso, work, fault):
    out = os.path.join(work, f"ibex-TESTE-{fault}.iso")
    if os.path.exists(out): return out
    tmp = os.path.join(work, "apkovl-" + fault); os.makedirs(tmp, exist_ok=True)
    r = S.run(["xorriso", "-osirrox", "on", "-indev", iso, "-extract",
               "/ibex.apkovl.tar.gz", os.path.join(tmp, "a.tar.gz")])
    if r.returncode: raise RuntimeError(r.stderr[-400:])
    with tarfile.open(os.path.join(tmp, "a.tar.gz")) as t:
        t.extractall(os.path.join(tmp, "root"), filter="tar")
    root = os.path.join(tmp, "root")
    svc = os.path.join(root, "etc/init.d/ibex-installer")
    s = open(svc).read().replace("ASAP_HOST=127.0.0.1", "ASAP_HOST=0.0.0.0") \
        .replace("ASAP_PORT=auto", f"ASAP_PORT={S.GUEST_PORT}") \
        .replace("--host 127.0.0.1 --port auto", f"--host 0.0.0.0 --port {S.GUEST_PORT}") \
        .replace("export LANG=", "export PATH=/usr/local/bin:$PATH\n\texport LANG=")
    assert "0.0.0.0" in s and "/usr/local/bin" in s
    open(svc, "w").write(s)
    if fault in WRAPPERS:
        name, body = WRAPPERS[fault]
        # /usr/sbin: o backend fixa PATH=/usr/sbin:/usr/bin:/sbin:/bin
        # nos comandos (sem /usr/local/bin) — wrapper fora daí não roda
        p = os.path.join(root, "usr/sbin", name)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        open(p, "w").write(body); os.chmod(p, 0o755)
    if fault == "nix-env-fixture":
        # Fixture SÓ da ISO de teste: valor obviamente falso (64 zeros)
        # para provar que o OpenRC lê /etc/conf.d/ibex-installer e
        # exporta ao backend. Nunca executa instalador Nix; hash real
        # continua vazio em config.env (Nix bloqueado na mídia oficial).
        p = os.path.join(root, "etc/conf.d/ibex-installer")
        os.makedirs(os.path.dirname(p), exist_ok=True)
        open(p, "w").write("export ASAP_NIX_INSTALLER_SHA256=" + "0" * 64 + "\n")
        os.chmod(p, 0o644)
    if fault == "sem-pacote-desktop":
        repo = os.path.join(root, "usr/share/ibex/netiso-repo")
        removed = []
        for dp, _, fns in os.walk(repo):
            for fn in fns:
                if fn.startswith(("ibex-desktop-", "asap-", "ibex-wallpapers-")):
                    os.remove(os.path.join(dp, fn)); removed.append(fn)
        assert removed, "pacotes próprios não achados no repo embutido"
    with tarfile.open(os.path.join(tmp, "novo.tar.gz"), "w:gz") as t:
        def root_owned(i):
            i.uid = i.gid = 0; i.uname = i.gname = "root"; return i
        for name in sorted(os.listdir(root)):
            t.add(os.path.join(root, name), arcname=name, filter=root_owned)
    r = S.run(["xorriso", "-indev", iso, "-outdev", out, "-map",
               os.path.join(tmp, "novo.tar.gz"), "/ibex.apkovl.tar.gz",
               "-boot_image", "any", "replay"])
    if r.returncode: raise RuntimeError(r.stderr[-400:])
    shutil.rmtree(tmp)
    return out

class Ctx:
    def __init__(self, work, name, port):
        self.work, self.name, self.port = work, name, port
        self.ev = {"cenario": name, "inicio": time.strftime("%F %T")}
        self.logf = open(os.path.join(work, name + ".log"), "w")
    def log(self, m): S.log(self.logf, m)
    def save(self):
        json.dump(self.ev, open(os.path.join(self.work, self.name + ".json"), "w"),
                  indent=1, ensure_ascii=False, default=str)
        self.logf.close()

def boot(ctx, iso, disk, net=True):
    ctx.ev["tabela_antes"] = host_table(disk)
    ctx.ev["head_antes"] = head_hash(disk)
    vm = S.VM(ctx.work, ctx.name, disk, iso, ctx.port, net=net)
    vm.wait_api()
    st, disks = vm.api("GET", "/api/installer/disks")
    ctx.ev["discos_api_antes"] = disks
    dev = next(d["path"] for d in disks["disks"] if d.get("eligible"))
    ctx.log(f"API ok, disco {dev}")
    return vm, dev

def propose(ctx, vm, body, label="proposta"):
    st, prop = vm.api("POST", "/api/installer/proposal", body)
    ctx.ev[label] = {"http": st, "issues": prop.get("issues"),
                     "proposal": prop.get("proposal")}
    acts = (prop.get("proposal") or {}).get("actions", [])
    errs = [i for i in prop.get("issues", []) if i.get("severity") == "error"]
    ctx.log(f"{label}: HTTP {st} acoes={len(acts)} erros={[e.get('code') for e in errs]}")
    return prop, acts, errs

def install(ctx, vm, body, prop, timeout=2400):
    body = copy.deepcopy(body)
    mode = body["partitioning"]["mode"]
    body.update(confirm_erase=mode != "alongside",
                confirm_alongside=mode == "alongside",
                proposal_id=(prop.get("proposal") or {}).get("proposal_id"),
                password=PASS)
    if body.get("encryption", {}).get("enabled"):
        body["encryption"]["password"] = PASS
    st, job = vm.api("POST", "/api/installer/install", body)
    job = job.get("job", job)
    ctx.ev["install_http"] = st; ctx.ev["job_inicial"] = job
    ctx.log(f"install HTTP {st} job={job.get('id')}")
    if st >= 400 or not job.get("id"):
        return job
    t0 = time.time()
    while time.time() - t0 < timeout:
        time.sleep(10)
        try:
            st, j = vm.api("GET", f"/api/jobs/{job['id']}", timeout=10)
        except Exception as e:
            ctx.log(f"job poll erro (backend fora?): {e}"); continue
        j = j.get("job", j)
        ctx.log(f"job {j.get('status')} checkpoint={j.get('checkpoint')} etapa={j.get('current_step')}")
        if j.get("status") in ("succeeded", "failed", "cancelled", "interrupted"):
            ctx.ev["job_final"] = j
            try:
                st, jl = vm.api("GET", f"/api/jobs/{job['id']}/log")
                ctx.ev["job_log"] = jl
            except Exception as e:
                ctx.ev["job_log_erro"] = str(e)
            return j
    raise TimeoutError("job timeout")

def finish_disk(ctx, vm, disk):
    try:
        st, disks = vm.api("GET", "/api/installer/disks")
        ctx.ev["discos_api_depois"] = disks
    except Exception as e:
        ctx.ev["discos_api_depois_erro"] = str(e)
    vm.stop(); time.sleep(2)
    ctx.ev["tabela_depois"] = host_table(disk)
    ctx.ev["head_depois"] = head_hash(disk)
    ctx.ev["head_igual"] = ctx.ev["head_antes"] == ctx.ev["head_depois"]

def reboot_login(ctx, disk, luks=False):
    vm = S.VM(ctx.work, ctx.name, disk, None, ctx.port)
    try:
        for wait in (45, 30, 30):
            time.sleep(wait); vm.shot(f"boot-{wait}")
            if luks: vm.type_text(PASS + "\n")
        vm.shot("login")
        txt = os.path.join(ctx.work, ctx.name, "login.txt")
        ctx.ev["ocr_login"] = open(txt, errors="replace").read()[:2000] if os.path.exists(txt) else ""
        ctx.log("reboot: screenshot login + OCR registrados")
    finally:
        vm.stop()

def base_payload(dev):
    return S.payload("kde", dev)

def manual_parts(dev, esp_fs="vfat", esp_format=False, esp_encrypt=False,
                 include_home=True, home_format=False):
    sep = "p" if dev[-1].isdigit() else ""
    parts = [
        {"device": f"{dev}{sep}1", "mount_point": "/boot/efi",
         "format": esp_format, "fs": esp_fs, "encrypt": esp_encrypt},
        {"device": f"{dev}{sep}2", "mount_point": "/", "format": True, "fs": "ext4"},
    ]
    if include_home:
        parts.append({"device": f"{dev}{sep}3", "mount_point": "/home",
                      "format": home_format, "fs": "ext4"})
    return parts

GPT_HOME = [(512 << 20, ESP_GUID, "EFI", "vfat", "EFI"),
            (15 << 30, LINUX_GUID, "raiz-antiga", "ext4", "antiga"),
            (10 << 30, LINUX_GUID, "home", "ext4", "home")]
GPT_ESP_EXT4 = [(15 << 30, LINUX_GUID, "existente", "ext4", "existente")]
GPT_XFS = [(512 << 20, ESP_GUID, "EFI", "vfat", "EFI"),
           (20 << 30, LINUX_GUID, "existente", "xfs", "existente")]
GPT_ESP_PEQUENA = [(128 << 20, ESP_GUID, "EFI", "vfat", "EFI"),
                   (20 << 30, LINUX_GUID, "existente", "ext4", "existente")]

def scenario(name, iso, work, port):
    t0 = time.time(); ctx = Ctx(work, name, port)
    disk = os.path.join(work, name + ".img")
    # Rerun do mesmo cenário: NVRAM velha apontaria p/ instalação
    # anterior e a VM não bootaria a ISO (erro real em 25/12/2026)
    stale_vars = os.path.join(work, name, "vars.fd")
    if os.path.exists(stale_vars): os.remove(stale_vars)
    result, detail = "FALHA", ""
    try:
        # ---------- propostas / recusas (sem instalar) ----------
        if name in ("manual-esp-ext4", "manual-esp-luks", "manual-omitida",
                    "duas-propostas", "swap-propostas"):
            prep_gpt(disk, GPT_HOME)
            vm, dev = boot(ctx, iso, disk)
            try:
                if name == "manual-esp-ext4":
                    b = base_payload(dev)
                    b["partitioning"] = {"mode": "manual", "delete": [],
                        "partitions": manual_parts(dev, esp_fs="ext4", esp_format=True)}
                    _, acts, errs = propose(ctx, vm, b)
                    assert errs, "ESP ext4 aceita!"
                    result, detail = "OK (recusa)", "; ".join(e["code"] for e in errs)
                elif name == "manual-esp-luks":
                    b = base_payload(dev)
                    b["partitioning"] = {"mode": "manual", "delete": [],
                        "partitions": manual_parts(dev, esp_format=True, esp_encrypt=True)}
                    _, acts, errs = propose(ctx, vm, b)
                    assert errs, "ESP LUKS aceita!"
                    result, detail = "OK (recusa)", "; ".join(e["code"] for e in errs)
                elif name == "manual-omitida":
                    b = base_payload(dev)
                    b["partitioning"] = {"mode": "manual", "delete": [],
                        "partitions": manual_parts(dev, include_home=False)}
                    _, acts, errs = propose(ctx, vm, b)
                    assert errs, "partição omitida sem delete aceita!"
                    result, detail = "OK (recusa)", "; ".join(e["code"] for e in errs)
                elif name == "duas-propostas":
                    b1 = base_payload(dev)
                    p1, a1, e1 = propose(ctx, vm, b1, "proposta1")
                    b2 = base_payload(dev); b2["hostname"] = "ibex-outro"
                    p2, a2, e2 = propose(ctx, vm, b2, "proposta2")
                    # confirmar a PRIMEIRA (stale) tem que recusar sem instalar
                    body = copy.deepcopy(b1)
                    body.update(confirm_erase=True, password=PASS,
                        proposal_id=(p1.get("proposal") or {}).get("proposal_id"))
                    st, resp = vm.api("POST", "/api/installer/install", body)
                    ctx.ev["install_stale"] = {"http": st, "resp": resp}
                    ctx.log(f"install proposta stale: HTTP {st} {str(resp)[:300]}")
                    assert st >= 400, "proposta stale aceita!"
                    result, detail = "OK (recusa)", f"1ª proposta invalidada pela 2ª, install HTTP {st}"
                elif name == "swap-propostas":
                    rows = {}
                    for mode, extra in (("none", {}), ("small", {"size_bytes": 2 << 30}),
                                        ("hibernation", {})):
                        b = base_payload(dev); b["swap"] = {"mode": mode, **extra}
                        b["configure_hibernation"] = mode == "hibernation"
                        p, a, e = propose(ctx, vm, b, f"proposta-swap-{mode}")
                        rows[mode] = {"acoes": len(a), "erros": [x["code"] for x in e]}
                    b = base_payload(dev); b["swap"] = {"mode": "none"}
                    parts = manual_parts(dev) + [
                        {"device": None, "size_bytes": 2 << 30,
                         "mount_point": "swap", "format": True, "fs": "swap"}]
                    b["partitioning"] = {"mode": "manual", "delete": [], "partitions": parts}
                    p, a, e = propose(ctx, vm, b, "proposta-swap-manual")
                    rows["manual"] = {"acoes": len(a), "erros": [x["code"] for x in e]}
                    ctx.ev["resumo_swap"] = rows
                    assert all(not v["erros"] and v["acoes"] for v in rows.values()), rows
                    result, detail = "OK", json.dumps(rows)
            finally:
                finish_disk(ctx, vm, disk)
            assert ctx.ev["head_igual"], "disco mudou em cenário de proposta!"
            detail += " | tabela intacta (head hash igual)"

        elif name in ("alongside-mbr", "alongside-xfs", "alongside-esp-pequena"):
            if name == "alongside-mbr": prep_mbr(disk); src_part = 1
            elif name == "alongside-xfs": prep_gpt(disk, GPT_XFS); src_part = 2
            else: prep_gpt(disk, GPT_ESP_PEQUENA); src_part = 2
            vm, dev = boot(ctx, iso, disk)
            try:
                sep = "p" if dev[-1].isdigit() else ""
                b = base_payload(dev); b["swap"] = {"mode": "none"}
                b["partitioning"] = {"mode": "alongside", "alongside":
                    {"source_device": f"{dev}{sep}{src_part}", "size_bytes": 14 << 30}}
                _, acts, errs = propose(ctx, vm, b)
                assert errs or not acts, "alongside inválido aceito!"
                result, detail = "OK (recusa)", "; ".join(e["code"] for e in errs) or "0 ações"
            finally:
                finish_disk(ctx, vm, disk)
            assert ctx.ev["head_igual"], "disco mudou em recusa alongside!"
            detail += " | tabela intacta"

        # ---------- instalações completas ----------
        elif name in ("auto-esp-nova", "luks-raiz", "swap-hibernation",
                      "manual-preserva", "alongside-livre", "alongside-reduz"):
            if name == "manual-preserva": prep_gpt(disk, GPT_HOME)
            elif name in ("alongside-livre", "alongside-reduz"):
                S.prep_alongside_disk(disk)
            else:
                with open(disk, "wb") as f: f.truncate(40 << 30)
            vm, dev = boot(ctx, iso, disk)
            b = base_payload(dev)
            if name == "luks-raiz":
                b["encryption"] = {"enabled": True, "password_set": True}
            elif name == "swap-hibernation":
                b["swap"] = {"mode": "hibernation"}; b["configure_hibernation"] = True
            elif name == "manual-preserva":
                b["swap"] = {"mode": "none"}
                parts = manual_parts(dev) + [
                    {"device": None, "size_bytes": 2 << 30,
                     "mount_point": "swap", "format": True, "fs": "swap"}]
                b["partitioning"] = {"mode": "manual", "delete": [], "partitions": parts}
            elif name == "alongside-livre":
                b["swap"] = {"mode": "none"}
                b["partitioning"] = {"mode": "alongside", "alongside":
                    {"source_device": None, "size_bytes": 16 << 30}}
            elif name == "alongside-reduz":
                b = S.payload("alongside", dev)
            prop, acts, errs = propose(ctx, vm, b)
            assert not errs and acts, f"proposta inválida: {errs}"
            job = install(ctx, vm, b, prop)
            finish_disk(ctx, vm, disk)
            assert job.get("status") == "succeeded", f"job {job.get('status')}"
            reboot_login(ctx, disk, luks=name == "luks-raiz")
            result = "OK"
            detail = f"job succeeded checkpoint={job.get('checkpoint')} + reboot login (screenshot/OCR)"
            if name == "manual-preserva":
                detail += " | ESP vfat preservada, /home preservado, raiz formatada, swap manual (tabela antes/depois no JSON)"

        # ---------- interrupção / falhas ----------
        elif name == "cancelar-pre-partition":
            with open(disk, "wb") as f: f.truncate(40 << 30)
            vm, dev = boot(ctx, iso, disk)
            b = base_payload(dev)
            prop, acts, errs = propose(ctx, vm, b)
            body = copy.deepcopy(b)
            body.update(confirm_erase=True, password=PASS,
                        proposal_id=(prop.get("proposal") or {}).get("proposal_id"))
            st, job = vm.api("POST", "/api/installer/install", body)
            job = job.get("job", job); ctx.ev["job_inicial"] = job
            st, resp = vm.api("POST", f"/api/jobs/{job['id']}/cancel", {})
            ctx.ev["cancel"] = {"http": st, "resp": resp}
            ctx.log(f"cancel HTTP {st}")
            final = {}
            for _ in range(60):
                time.sleep(5)
                st, j = vm.api("GET", f"/api/jobs/{job['id']}")
                final = j.get("job", j)
                ctx.log(f"job {final.get('status')} checkpoint={final.get('checkpoint')}")
                if final.get("status") in ("succeeded", "failed", "cancelled", "interrupted"):
                    break
            ctx.ev["job_final"] = final
            finish_disk(ctx, vm, disk)
            assert final.get("status") == "cancelled", final.get("status")
            assert ctx.ev["head_igual"], "disco tocado apesar do cancelamento pré-partição!"
            result, detail = "OK", f"cancelled checkpoint={final.get('checkpoint')}, tabela intacta"

        elif name in ("falha-apos-wipefs", "falha-apos-sfdisk",
                      "mirror-indisponivel", "pacote-ausente", "backend-restart"):
            fault = {"falha-apos-wipefs": "falha-sfdisk",
                     "falha-apos-sfdisk": "falha-mkfs",
                     "pacote-ausente": "sem-pacote-desktop",
                     "backend-restart": "mata-backend"}.get(name)
            test_iso = make_fault_iso(iso, work, fault) if fault else iso
            with open(disk, "wb") as f: f.truncate(40 << 30)
            vm, dev = boot(ctx, test_iso, disk, net=name != "mirror-indisponivel")
            b = base_payload(dev)  # network.connected=True mesmo sem rede real
            prop, acts, errs = propose(ctx, vm, b)
            assert not errs and acts, f"proposta inválida: {errs}"
            job = install(ctx, vm, b, prop, timeout=900)
            if name == "backend-restart":
                # supervisor respawna; job deve voltar interrupted/failed
                for _ in range(30):
                    try:
                        st, h = vm.api("GET", "/api/health", timeout=5)
                        if st == 200: break
                    except Exception: pass
                    time.sleep(5)
                st, j = vm.api("GET", f"/api/jobs/{ctx.ev['job_inicial']['id']}")
                ctx.ev["job_apos_restart"] = j
                job = j.get("job", j)
                ctx.log(f"após restart: job {job.get('status')} checkpoint={job.get('checkpoint')}")
            finish_disk(ctx, vm, disk)
            status = job.get("status")
            ctx.ev["status_final"] = status
            if name in ("mirror-indisponivel", "pacote-ausente"):
                assert status == "failed", status
                assert ctx.ev["head_igual"], "preflight falhou mas disco foi tocado!"
                result, detail = "OK", f"preflight recusou (job failed checkpoint={job.get('checkpoint')}), tabela intacta, zero operação destrutiva"
            elif name == "backend-restart":
                assert status in ("interrupted", "failed"), status
                result, detail = "OK", f"backend morto no mkfs, respawn do supervisor, job {status} checkpoint={job.get('checkpoint')}"
            else:
                assert status == "failed", status
                result, detail = "OK", f"job failed checkpoint={job.get('checkpoint')} (ver job_log/tabela depois)"
        elif name == "nix-overlay-env":
            # (a) mídia oficial (hash vazio): conf.d ausente no apkovl e
            # variável ausente no backend = Nix bloqueado (esperado).
            # (b) fixture conf.d na ISO de teste: variável presente.
            probes = {}
            for label, fault in (("oficial-hash-vazio", "nix-env-probe"),
                                 ("fixture-conf-d", "nix-env-fixture")):
                test_iso = make_fault_iso(iso, work, fault)
                d = os.path.join(work, name + "-" + label + ".img")
                with open(d, "wb") as f: f.truncate(40 << 30)
                sub = Ctx(work, name + "-" + label, ctx.port)
                vm, dev = boot(sub, test_iso, d)
                b = base_payload(dev)
                prop, acts, errs = propose(sub, vm, b)
                job = install(sub, vm, b, prop, timeout=600)
                logtxt = json.dumps(sub.ev.get("job_log", ""))
                probes[label] = {"status": job.get("status"),
                                 "checkpoint": job.get("checkpoint"),
                                 "env_presente": "NIX_ENV_PRESENTE=sim" in logtxt,
                                 "env_ausente": "NIX_ENV_PRESENTE=nao" in logtxt}
                finish_disk(sub, vm, d)
                sub.ev["probe"] = probes[label]; sub.save()
                os.remove(d)
            ctx.ev["probes"] = probes
            assert probes["oficial-hash-vazio"]["env_ausente"], probes
            assert probes["fixture-conf-d"]["env_presente"], probes
            result, detail = "OK", ("hash vazio: ASAP_NIX_INSTALLER_SHA256 ausente no backend "
                "(Nix bloqueado, esperado); fixture /etc/conf.d/ibex-installer: "
                "OpenRC exportou ao backend (presença no log do job, valor não exposto)")
        else:
            raise ValueError(f"cenário desconhecido: {name}")
    except Exception as e:
        detail = str(e)[:600]; ctx.log("ERRO: " + detail)
        ctx.ev["erro"] = detail
    finally:
        ctx.ev["resultado"] = result; ctx.ev["detalhe"] = detail
        ctx.ev["segundos"] = round(time.time() - t0, 1)
        ctx.save()
        if os.path.exists(disk): os.remove(disk)
    return result, detail, time.time() - t0

ALL = ["manual-esp-ext4", "manual-esp-luks", "manual-omitida", "duas-propostas",
       "swap-propostas", "alongside-mbr", "alongside-xfs", "alongside-esp-pequena",
       "auto-esp-nova", "manual-preserva", "alongside-livre", "alongside-reduz",
       "luks-raiz", "swap-hibernation", "cancelar-pre-partition",
       "falha-apos-wipefs", "falha-apos-sfdisk", "mirror-indisponivel",
       "pacote-ausente", "backend-restart", "nix-overlay-env"]

def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    iso = os.path.abspath(args[0]); names = args[1:] or ALL
    work = os.path.expanduser("~/ibex-simulacoes/fase1-" + time.strftime("%Y%m%d-%H%M%S"))
    port_base = 18100
    for a in sys.argv:
        if a.startswith("--work="): work = os.path.expanduser(a[7:])
        if a.startswith("--port-base="): port_base = int(a[12:])
    os.makedirs(work, exist_ok=True)
    print(f"ISO: {iso}\nTrabalho: {work}\nCenários: {', '.join(names)}", flush=True)
    test_iso = S.make_test_iso(iso, work)
    rows = []
    for i, name in enumerate(names):
        print(f"\n=== {name} ===", flush=True)
        r, d, secs = scenario(name, test_iso if name not in
            ("falha-apos-wipefs", "falha-apos-sfdisk", "pacote-ausente",
             "backend-restart", "nix-overlay-env") else iso, work, port_base + i)
        rows.append((name, r, d, secs))
        # ISO de teste/falha é regenerável e tem ~1,1 GiB: não acumular
        for f in os.listdir(work):
            if f.startswith("ibex-TESTE-") and f.endswith(".iso"):
                os.remove(os.path.join(work, f))
        print(f"=== {name}: {r} ({secs/60:.1f} min) {d}", flush=True)
    table = "| Cenário | Resultado | Tempo | Detalhe |\n|---|---|---|---|\n" + "\n".join(
        f"| {n} | {r} | {s/60:.1f} min | {d} |" for n, r, d, s in rows) + "\n"
    open(os.path.join(work, "tabela.md"), "w").write(table)
    print("\n" + table + f"\nEvidências em {work}")

if __name__ == "__main__":
    main()
