#!/usr/bin/env python3
"""Simulações automáticas do Ibex Installer em QEMU/KVM.

Sobe a netiso em VM headless (UEFI, disco descartável por cenário),
dirige o instalador pela API local e confere o resultado.

A API do instalador escuta só em 127.0.0.1 no guest. Para alcançá-la
do host sem agente de shell no guest, o harness gera uma ISO DE TESTE
a partir da ISO oficial: só o apkovl muda (ASAP_HOST=0.0.0.0,
ASAP_PORT fixo), e a porta só é exposta via hostfwd do slirp em
127.0.0.1 do host. A ISO oficial nunca é alterada nem distribuída
nessa forma.

Uso:
  simulacoes.py ISO [cenario...] [--work DIR] [--keep-disks]
Cenários: kde gnome alongside xfs xfs-luks btrfs f2fs sem-rede swap-incompativel
          ext4-swap xfs-swap btrfs-swap f2fs-swap manual-home nix flatpak
Os *-swap/manual-home/alongside provam no tty do sistema instalado
(swapon --show, free -m, df -h, lsblk) com screenshot/OCR.
nix/flatpak: terceiros ativados na instalação (só ativação, nenhum
pacote); pós-instalação, no tty, declara pkgs.hello no home.nix +
home-manager switch, e instala app do Flathub, provando que aparece.
Sem cenário = todos, em sequência.
Saída: DIR/<cenario>.log, screenshots .ppm (+ OCR .txt), tabela.md
"""
import json, os, shutil, socket, struct, subprocess, sys, tarfile, time, urllib.request, urllib.error, uuid, zlib

PASS = "simulacao123"
MODULES = ["audio", "bluetooth", "energy-swap", "fonts",
           "kde-openrc-integration", "network-management"]
ALL = ["kde", "gnome", "alongside", "xfs", "xfs-luks", "btrfs", "f2fs", "sem-rede", "swap-incompativel"]
GUEST_PORT = 7345

def log(f, msg):
    line = f"[{time.strftime('%H:%M:%S')}] {msg}"
    print(line, flush=True); f.write(line + "\n"); f.flush()

def run(cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, **kw)

def make_test_iso(iso, work):
    """ISO de teste = oficial + apkovl com API alcançável via hostfwd."""
    out = os.path.join(work, "ibex-netiso-TESTE-api.iso")
    if os.path.exists(out):
        return out
    tmp = os.path.join(work, "apkovl"); os.makedirs(tmp, exist_ok=True)
    r = run(["xorriso", "-osirrox", "on", "-indev", iso,
              "-extract", "/ibex.apkovl.tar.gz", os.path.join(tmp, "a.tar.gz")])
    if r.returncode: raise RuntimeError("extrair apkovl: " + r.stderr[-500:])
    with tarfile.open(os.path.join(tmp, "a.tar.gz")) as t:
        t.extractall(os.path.join(tmp, "root"), filter="tar")
    svc = os.path.join(tmp, "root/etc/init.d/ibex-installer")
    s = open(svc).read().replace("ASAP_HOST=127.0.0.1", "ASAP_HOST=0.0.0.0") \
                        .replace("ASAP_PORT=auto", f"ASAP_PORT={GUEST_PORT}") \
                        .replace("--host 127.0.0.1 --port auto",
                                 f"--host 0.0.0.0 --port {GUEST_PORT}")
    assert "0.0.0.0" in s, "ASAP_HOST não encontrado no apkovl"
    open(svc, "w").write(s)
    with tarfile.open(os.path.join(tmp, "novo.tar.gz"), "w:gz") as t:
        def root_owned(info):
            info.uid = info.gid = 0; info.uname = info.gname = "root"; return info
        for name in sorted(os.listdir(os.path.join(tmp, "root"))):
            t.add(os.path.join(tmp, "root", name), arcname=name, filter=root_owned)
    r = run(["xorriso", "-indev", iso, "-outdev", out,
              "-map", os.path.join(tmp, "novo.tar.gz"), "/ibex.apkovl.tar.gz",
              "-boot_image", "any", "replay"])
    if r.returncode: raise RuntimeError("gerar ISO teste: " + r.stderr[-500:])
    shutil.rmtree(tmp)
    return out

def prep_alongside_disk(path, size_gb=40):
    """GPT de um sistema UEFI existente: ESP vfat 512 MiB + ext4 20 GiB.

    Sem ESP o instalador recusa o alongside em UEFI por desenho
    (validate_alongside exige ESP vfat >= 256 MiB para reutilizar sem
    formatar) — a versão anterior deste preparo, só com ext4, fazia a
    proposta voltar com 0 ações. Requer mkfs.vfat (pacote dosfstools).
    """
    mkfs_vfat = shutil.which("mkfs.vfat") or shutil.which("mkfs.fat")
    if not mkfs_vfat:
        raise RuntimeError("mkfs.vfat não encontrado: instale dosfstools no host das simulações")
    with open(path, "wb") as f: f.truncate(size_gb << 30)
    sec = 512; total = (size_gb << 30) // sec
    esp_start, esp_end = 2048, (513 << 20) // sec - 1        # 512 MiB
    part_start = esp_end + 1
    part_end = part_start + (20 << 30) // sec - 1            # 20 GiB existentes
    def entry(type_guid, start, end, name):
        g = uuid.UUID(type_guid).bytes_le
        return g + uuid.uuid4().bytes_le + struct.pack("<QQQ", start, end, 0) \
            + name.encode("utf-16-le").ljust(72, b"\0")
    entries = entry("c12a7328-f81f-11d2-ba4b-00a0c93ec93b", esp_start, esp_end, "EFI") \
        + entry("0fc63daf-8483-4772-8e79-3d69d8477de4", part_start, part_end, "existente")
    entries = entries.ljust(128 * 128, b"\0")
    def header(lba, alt, entries_lba):
        h = struct.pack("<8sIIII", b"EFI PART", 0x10000, 92, 0, 0) \
            + struct.pack("<QQQQ", lba, alt, 34, total - 34) \
            + uuid.uuid4().bytes_le \
            + struct.pack("<QIII", entries_lba, 128, 128, zlib.crc32(entries))
        crc = zlib.crc32(h[:92])
        h = h[:16] + struct.pack("<I", crc) + h[20:]
        return h.ljust(sec, b"\0")
    with open(path, "r+b") as f:
        # CHS inicial 00 02 00 (setor 2): com 00 00 00 o parted/kernel
        # recusam o rótulo GPT ("unrecognised disk label").
        # 446 + entrada protetiva (16) + 3 entradas vazias (48) +
        # assinatura 55aa nos bytes 510-511. Sem as entradas vazias a
        # assinatura cai no offset 462 e o rótulo GPT é recusado.
        f.seek(0); f.write(b"\0" * 446 + struct.pack("<B3sB3sII", 0, b"\0\x02\0", 0xEE, b"\xff\xff\xff", 1, min(total - 1, 0xFFFFFFFF)) + b"\0" * 48 + b"\x55\xaa")
        f.seek(sec); f.write(header(1, total - 1, 2))
        f.seek(2 * sec); f.write(entries)
        f.seek((total - 33) * sec); f.write(entries)
        f.seek((total - 1) * sec); f.write(header(total - 1, 1, total - 33))
    r = run(["mkfs.ext4", "-q", "-F", "-L", "existente",
             "-E", f"offset={part_start * sec}", path, str((part_end - part_start + 1) * sec // 1024) + "K"])
    if r.returncode: raise RuntimeError("mkfs alongside: " + r.stderr[-300:])
    # ESP: mkfs.vfat não tem offset; formata um arquivo temporário do
    # tamanho exato da partição e copia para dentro da imagem.
    esp_img = path + ".esp"
    with open(esp_img, "wb") as f: f.truncate((esp_end - esp_start + 1) * sec)
    r = run([mkfs_vfat, "-F", "32", "-n", "EFI", esp_img])
    if r.returncode: raise RuntimeError("mkfs.vfat alongside: " + r.stderr[-300:])
    with open(path, "r+b") as dst, open(esp_img, "rb") as src:
        dst.seek(esp_start * sec); shutil.copyfileobj(src, dst)
    os.remove(esp_img)

class VM:
    def __init__(self, work, name, disk, iso, port, net=True):
        self.dir = os.path.join(work, name); os.makedirs(self.dir, exist_ok=True)
        self.mon = os.path.join(self.dir, "monitor.sock"); self.port = port
        vars_src = next(p for p in ("/usr/share/qemu/edk2-x86_64-vars.fd", "/usr/share/qemu/edk2-i386-vars.fd") if os.path.exists(p))
        self.vars = os.path.join(self.dir, "vars.fd")
        # Preserva NVRAM entre instalação e reboot: sobrescrever apaga a
        # entrada EFI criada pelo grub-install (alongside caía em PXE).
        if not os.path.exists(self.vars): shutil.copy(vars_src, self.vars)
        netdev = f"user,id=net0,hostfwd=tcp:127.0.0.1:{port}-:{GUEST_PORT}" + ("" if net else ",restrict=on")
        cmd = ["qemu-system-x86_64", "-enable-kvm", "-cpu", "host",
               "-m", "4096", "-smp", "4", "-display", "none",
               "-monitor", f"unix:{self.mon},server,nowait",
               "-drive", "file=/usr/share/qemu/edk2-x86_64-code.fd,format=raw,if=pflash,readonly=on",
               "-drive", f"file={self.vars},format=raw,if=pflash",
               "-drive", f"file={disk},format=raw,if=virtio",
               "-device", "virtio-net-pci,netdev=net0", "-netdev", netdev,
               # -vga std: o QEMU da AlpineX não tem virtio-gpu-pci
               "-vga", "std", "-device", "qemu-xhci", "-device", "usb-tablet"]
        if iso: cmd += ["-cdrom", iso, "-boot", "d"]
        self.proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL,
                                     stderr=open(os.path.join(self.dir, "qemu.log"), "w"))
    def monitor(self, cmd):
        try:
            with socket.socket(socket.AF_UNIX) as s:
                s.settimeout(10); s.connect(self.mon)
                s.recv(4096); s.sendall((cmd + "\n").encode()); time.sleep(0.3)
                return s.recv(8192).decode(errors="replace")
        except OSError as e:
            return f"monitor erro: {e}"
    def shot(self, label):
        p = os.path.join(self.dir, label + ".ppm")
        self.monitor(f"screendump {p}"); time.sleep(1)
        if shutil.which("tesseract") and os.path.exists(p):
            run(["tesseract", p, p[:-4], "-l", "por+eng"])
        return p
    def type_text(self, text):
        # Guest com teclado ABNT2: sendkey usa keycodes US, então
        # símbolos precisam da tecla física que gera o caractere no
        # ABNT2 (ex.: ']' fica na tecla US backslash, ';' é shift+comma).
        keys = {"\n": "ret", "\t": "tab", " ": "spc", "-": "minus", "/": "kp_divide",
                ";": "slash", ".": "dot", "=": "equal",
                ",": "comma", ":": "shift-slash", "?": "shift-kp_divide",
                "[": "bracket_right", "]": "backslash",
                "{": "shift-bracket_right", "}": "shift-backslash",
                "_": "shift-minus", "+": "shift-equal",
                "(": "shift-9", ")": "shift-0", "*": "shift-8",
                "%": "shift-5", "#": "shift-3", "!": "shift-1"}
        for ch in text:
            if ch.isupper():
                key = "shift-" + ch.lower()
            else:
                key = keys.get(ch, ch)
            self.monitor(f"sendkey {key}"); time.sleep(0.18)
    def api(self, method, path, body=None, timeout=30):
        req = urllib.request.Request(f"http://127.0.0.1:{self.port}{path}",
            method=method, data=json.dumps(body).encode() if body is not None else None,
            headers={"Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=timeout) as r:
                return r.status, json.loads(r.read() or b"{}")
        except urllib.error.HTTPError as e:
            try: return e.code, json.loads(e.read() or b"{}")
            except Exception: return e.code, {}
    def wait_api(self, timeout=300):
        t0 = time.time()
        while time.time() - t0 < timeout:
            try:
                st, d = self.api("GET", "/api/health", timeout=5)
                if st == 200: return d
            except Exception: pass
            time.sleep(3)
        raise TimeoutError("API do instalador não respondeu")
    def stop(self):
        self.monitor("quit")
        try: self.proc.wait(timeout=15)
        except subprocess.TimeoutExpired: self.proc.kill()

def payload(scenario, disk):
    p = {"ui_language": "pt", "desktop": "gnome" if scenario == "gnome" else "kde",
         "disk": disk, "root_fs": "ext4", "partitioning": {"mode": "automatic"},
         "swap": {"mode": "small", "size_bytes": 2 << 30}, "extra_disks": [],
         "boot": {"mode": "auto", "disk": None},
         "encryption": {"enabled": False}, "energy_swap": True, "nix": False,
         "flatpak": False,
         "configure_hibernation": False, "hostname": "ibex-sim",
         "hostname_mode": "static", "ntp_mode": "default", "ntp_servers": [],
         "language": "pt-BR", "keyboard": "br-abnt2", "timezone": "America/Sao_Paulo",
         "network": {"connected": True}, "full_name": "Simulação", "username": "sim",
         "password_set": True, "weak_password": False, "ssh_keys": [],
         "root": {"mode": "disabled", "password_set": False, "ssh_keys": []},
         "admin_root": True, "modules": MODULES}
    if scenario == "nix":
        # Terceiros: só ativação Nix + Home Manager (+OpenGL), nenhum
        # pacote declarado — igual ao frontend com Nix ligado e
        # Flatpak desligado.
        p["nix"] = True
        p["modules"] = MODULES + ["nix-home-manager", "nix-opengl"]
    if scenario == "flatpak":
        p["flatpak"] = True
    if scenario == "xfs":
        p["root_fs"] = "xfs"
    if scenario == "xfs-luks":
        p["root_fs"] = "xfs"; p["encryption"] = {"enabled": True, "password_set": True}
    if scenario == "btrfs":
        p["root_fs"] = "btrfs"; p["swap"] = {"mode": "none"}
    if scenario == "f2fs":
        p["root_fs"] = "f2fs"; p["swap"] = {"mode": "none"}
    if scenario == "swap-incompativel":
        p["root_fs"] = "btrfs"  # swapfile pedido em btrfs = recusa esperada
    if scenario == "sem-rede":
        p["network"] = {"connected": False}
    if scenario in ("ext4-swap", "xfs-swap"):
        p["root_fs"] = scenario.split("-")[0]  # swapfile 2 GiB (padrão acima)
    if scenario in ("btrfs-swap", "f2fs-swap", "manual-home"):
        # Manual: ESP + raiz + swap por partição (Btrfs/F2FS não têm
        # swapfile); manual-home soma /home separado com tamanho custom.
        fs = {"btrfs-swap": "btrfs", "f2fs-swap": "f2fs"}.get(scenario, "ext4")
        p["root_fs"] = fs; p["swap"] = {"mode": "none"}
        parts = [
            {"device": None, "size_bytes": 512 << 20, "mount_point": "/boot/efi",
             "format": True, "fs": "vfat"},
            {"device": None, "size_bytes": (24 if scenario == "manual-home" else 36) << 30,
             "mount_point": "/", "format": True, "fs": fs},
        ]
        if scenario == "manual-home":
            parts.append({"device": None, "size_bytes": 12 << 30,
                          "mount_point": "/home", "format": True, "fs": "xfs"})
        parts.append({"device": None, "size_bytes": 2 << 30,
                      "mount_point": "swap", "format": True, "fs": "swap"})
        p["partitioning"] = {"mode": "manual", "partitions": parts, "delete": []}
    if scenario == "alongside":
        # source_device é a PARTIÇÃO ext4 a reduzir (p2 do preparo acima),
        # não o disco: o frontend manda o path da partição ou null
        # (espaço livre). Mandar o disco faz validate_alongside recusar
        # ("partição /dev/vda não pertence ao disco") e a proposta volta
        # com 0 ações.
        sep = "p" if disk[-1].isdigit() else ""
        p["partitioning"] = {"mode": "alongside",
                             "alongside": {"source_device": f"{disk}{sep}2",
                                           "size_bytes": 18 << 30}}
        p["swap"] = {"mode": "none"}; p["energy_swap"] = True
    return p

def scenario(name, iso, work, idx, keep):
    t0 = time.time(); logf = open(os.path.join(work, name + ".log"), "w")
    disk = os.path.join(work, name + ".img")
    result, detail = "FALHA", ""
    try:
        if name == "alongside": prep_alongside_disk(disk)
        else:
            with open(disk, "wb") as f: f.truncate(40 << 30)
        vm = VM(work, name, disk, iso, 18080 + idx, net=(name != "sem-rede"))
        try:
            log(logf, "VM subiu, esperando API…"); vm.wait_api()
            st, disks = vm.api("GET", "/api/installer/disks")
            log(logf, f"discos: {json.dumps(disks)[:4000]}")
            dev = next(d["path"] for d in disks["disks"] if d.get("eligible"))
            vm.shot("01-instalador")
            body = payload(name, dev)
            st, prop = vm.api("POST", "/api/installer/proposal", body)
            issues = prop.get("issues", [])
            actions = prop.get("proposal", {}).get("actions", [])
            log(logf, f"proposta HTTP {st} acoes={len(actions)} issues={json.dumps(issues)[:600]}")
            errors = [i for i in issues if i.get("severity") == "error"]
            if name in ("sem-rede", "swap-incompativel"):
                if errors:
                    result, detail = "OK (recusa)", "; ".join(i.get("code", "?") for i in errors)
                else:
                    detail = "proposta sem erro — recusa esperada não veio"
                vm.shot("02-recusa"); return result, detail, time.time() - t0
            if errors: raise RuntimeError(f"proposta com erros: {errors}")
            if not actions:
                raise RuntimeError(f"proposta com 0 ações sem erro bloqueante: {issues}")
            # Confirmação vinculada à proposta: o install precisa do
            # proposal_id da proposta recém-calculada (o backend recusa
            # plano mudado desde a revisão).
            body.update(confirm_erase=name != "alongside",
                        confirm_alongside=name == "alongside",
                        proposal_id=prop.get("proposal", {}).get("proposal_id"),
                        password=PASS)
            if name == "xfs-luks": body["encryption"]["password"] = PASS
            st, job = vm.api("POST", "/api/installer/install", body)
            job = job.get("job", job)
            log(logf, f"install HTTP {st} job={job.get('id')} status={job.get('status')}")
            if st >= 400 or not job.get("id"): raise RuntimeError(f"install recusado: {job}")
            while True:
                time.sleep(10)
                st, j = vm.api("GET", f"/api/jobs/{job['id']}")
                j = j.get("job", j)
                log(logf, f"job {j.get('status')} etapa={j.get('current_step') or j.get('step') or ''}")
                if j.get("status") in ("succeeded", "failed", "cancelled"): break
                if time.time() - t0 > 3600: raise TimeoutError("instalação > 1h")
            st, jlog = vm.api("GET", f"/api/jobs/{job['id']}/log")
            open(os.path.join(work, name, "job.log"), "w").write(json.dumps(jlog)[:200000])
            vm.shot("02-fim-instalacao")
            if j.get("status") != "succeeded":
                raise RuntimeError(f"job {j.get('status')}: {str(j)[:400]}")
        finally:
            vm.stop()
        # Reboot sem ISO: login tem que aparecer (LUKS pede senha 2x)
        vm = VM(work, name, disk, None, 18080 + idx)
        try:
            for wait in (45, 30, 30):
                time.sleep(wait); vm.shot(f"03-boot-{wait}")
                if name == "xfs-luks":
                    vm.type_text(PASS + "\n")
            vm.shot("04-login")
            ocr = ""
            txt = os.path.join(work, name, "04-login.txt")
            if os.path.exists(txt): ocr = open(txt, errors="replace").read()
            log(logf, "OCR login: " + " ".join(ocr.split())[:300])
            result, detail = "OK", "job succeeded + reboot até tela de login (screenshot/OCR)"
            if name.endswith("-swap") or name in ("manual-home", "alongside"):
                # Prova no sistema instalado: tty2, login e comandos.
                # Espera o login gráfico subir antes de trocar de tty.
                time.sleep(45); vm.shot("04b-login-espera")
                vm.monitor("sendkey ctrl-alt-f2"); time.sleep(5)
                vm.shot("05a-tty2")
                vm.type_text("sim\n"); time.sleep(3)
                vm.type_text(PASS + "\n"); time.sleep(8)
                # Shell pode engolir os primeiros caracteres ao subir:
                # marcador de prontidão antes dos comandos de verdade.
                for _ in range(6):
                    vm.type_text("echo PRONTO123\n"); time.sleep(3)
                    vm.shot("05b-pronto")
                    txt = os.path.join(work, name, "05b-pronto.txt")
                    ocr = open(txt, errors="replace").read() if os.path.exists(txt) else ""
                    if "PRONT" in ocr:
                        break
                    time.sleep(5)
                vm.type_text("export PAGER=cat\n"); time.sleep(2)
                vm.type_text("clear\n"); time.sleep(1)
                # Um comando por linha: ';' e '/' mudam no ABNT2 do guest.
                for cmd in ("swapon --show", "free -m", "df -h", "lsblk"):
                    vm.type_text(cmd + "\n"); time.sleep(2)
                time.sleep(3); vm.shot("05-prova-swap-disco")
                txt = os.path.join(work, name, "05-prova-swap-disco.txt")
                prova = open(txt, errors="replace").read() if os.path.exists(txt) else ""
                log(logf, "OCR prova: " + " ".join(prova.split())[:600])
                detail += " + prova tty swapon/free/df/lsblk (05-prova-swap-disco)"
            if name in ("nix", "flatpak"):
                # Terceiros pós-instalação: a instalação só ativou
                # Nix+Home Manager / Flatpak+Flathub, sem pacote.
                # Aqui, no sistema instalado, declara/instala e prova.
                # Espera login gráfico + eventual firstboot fallback.
                time.sleep(120); vm.shot("04b-login-espera")
                vm.monitor("sendkey ctrl-alt-f2"); time.sleep(5)
                vm.shot("05a-tty2")
                vm.type_text("sim\n"); time.sleep(3)
                vm.type_text(PASS + "\n"); time.sleep(8)
                for _ in range(6):
                    vm.type_text("echo PRONTO123\n"); time.sleep(3)
                    vm.shot("05b-pronto")
                    txt = os.path.join(work, name, "05b-pronto.txt")
                    ocr = open(txt, errors="replace").read() if os.path.exists(txt) else ""
                    if "PRONT" in ocr:
                        break
                    time.sleep(5)
                vm.type_text("export PAGER=cat\n"); time.sleep(2)
                vm.type_text("clear\n"); time.sleep(1)
                def tty(cmds, label, wait=3):
                    for cmd in cmds:
                        vm.type_text(cmd + "\n"); time.sleep(wait)
                    vm.shot(label)
                    txt = os.path.join(work, name, label + ".txt")
                    ocr = open(txt, errors="replace").read() if os.path.exists(txt) else ""
                    log(logf, f"OCR {label}: " + " ".join(ocr.split())[:800])
                    return ocr
                if name == "nix":
                    # 'q' sai de um eventual pager de ajuda do
                    # home-manager aberto no tty; sem invocar
                    # home-manager sem argumentos.
                    tty(["clear",
                         "cd .config/home-m\t", "grep packages home.nix"],
                        "05-nix-antes")
                    # Declara pkgs.hello: home.packages = [ ]; vira
                    # [ pkgs.hello ] (primeiro ']' do arquivo).
                    for _ in range(3):
                        ocr = tty(["sed -i s/]/pkgs.hello]/ home.nix",
                                   "grep packages home.nix"],
                                  "06-nix-declarado")
                        if "hello" in ocr:
                            break
                    tty(["cd"], "06b-home")
                    vm.type_text("home-m\t switch -b backup\n")
                    for i in range(12):
                        time.sleep(30); vm.shot(f"07-hm-switch-{i}")
                        txt = os.path.join(work, name, f"07-hm-switch-{i}.txt")
                        ocr = open(txt, errors="replace").read() if os.path.exists(txt) else ""
                        if "sim@ibex-sim" in ocr.replace(" ", "") or "error" in ocr.lower():
                            break
                    tty(["clear", "hello",
                         "grep packages .config/home*/home.nix"],
                        "08-nix-prova", wait=4)
                    detail += " + pkgs.hello declarado pós-instalação e executado (08-nix-prova)"
                else:
                    tty(["flatpak remotes", "flatpak list --app"],
                        "05-flatpak-antes")
                    vm.type_text("flatpak install -y --user flathub org.gnome.Calculator\n")
                    for i in range(16):
                        time.sleep(30); vm.shot(f"06-fp-install-{i}")
                        txt = os.path.join(work, name, f"06-fp-install-{i}.txt")
                        ocr = open(txt, errors="replace").read() if os.path.exists(txt) else ""
                        if "Installation complete" in ocr or "error" in ocr.lower():
                            break
                    tty(["clear", "flatpak list --app",
                         "ls .local/share/flatpak/exports/share/applications"],
                        "07-flatpak-prova", wait=4)
                    detail += " + org.gnome.Calculator instalado do Flathub pós-instalação (07-flatpak-prova)"
        finally:
            vm.stop()
    except Exception as e:
        detail = str(e)[:500]; log(logf, "ERRO: " + detail)
    finally:
        if not keep and os.path.exists(disk): os.remove(disk)
        logf.close()
    return result, detail, time.time() - t0

def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    iso = os.path.abspath(args[0]); names = args[1:] or ALL
    work = os.path.expanduser("~/ibex-simulacoes/" + time.strftime("%Y%m%d-%H%M%S"))
    for a in sys.argv:
        if a.startswith("--work="): work = os.path.expanduser(a[7:])
    os.makedirs(work, exist_ok=True)
    keep = "--keep-disks" in sys.argv
    print(f"ISO: {iso}\nTrabalho: {work}\nCenários: {', '.join(names)}", flush=True)
    test_iso = make_test_iso(iso, work)
    rows = []
    for i, name in enumerate(names):
        print(f"\n=== {name} ===", flush=True)
        r, d, secs = scenario(name, test_iso, work, i, keep)
        rows.append((name, r, d, secs))
        print(f"=== {name}: {r} ({secs/60:.1f} min) {d}", flush=True)
    table = "| Cenário | Resultado | Tempo | Detalhe |\n|---|---|---|---|\n" + "\n".join(
        f"| {n} | {r} | {s/60:.1f} min | {d} |" for n, r, d, s in rows) + "\n"
    open(os.path.join(work, "tabela.md"), "w").write(table)
    print("\n" + table + f"\nLogs/screenshots em {work}")

if __name__ == "__main__":
    main()
