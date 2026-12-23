# Guia de teste rápido — Minha Distro (KDE Plasma)

Para testar a ISO sem perder tempo: confira o arquivo, monte a VM do
jeito certo e saiba o que esperar em cada etapa.

## 1. Confira o download (30 segundos)

A ISO tem 1,5–1,9 GB. Se o download corromper, o boot trava sem
explicação — vale conferir o SHA256 antes:

- **Windows (PowerShell):** `Get-FileHash .\minha-distro-*.iso -Algorithm SHA256`
- **Linux/macOS:** `sha256sum minha-distro-*.iso`

Compare com o SHA256 que acompanha a ISO. Se não bater, baixe de novo.

## 2. Monte a VM do jeito rápido

O erro nº 1 de lentidão é a **virtualização desligada**: sem KVM/VT-x,
o processador é emulado e o boot leva 10× mais. O nº 2 é **RAM curta**:
no modo live o sistema instala os pacotes na memória.

| Ajuste | Valor |
|---|---|
| RAM | **8 GB** (mínimo 6 GB na v0.1; a lite roda com 5–6 GB) |
| Processadores | **4 núcleos** |
| Virtualização | **Ligada** (KVM no Linux, VT-x/AMD-V no VirtualBox/VMware) |
| Vídeo | VMSVGA (VirtualBox) ou virtio-gpu (QEMU/KVM), memória de vídeo 128 MB+, aceleração 3D ligada |
| Firmware | UEFI (EFI) |
| Boot | ISO como CD/DVD, boot pelo CD primeiro |

**QEMU/KVM (Linux):** use o script do projeto — ele já liga o KVM,
dá 8 GB e 4 núcleos:

```sh
sh scripts/test-qemu.sh out/minha-distro-0.1.0-kde-x86_64.iso
# para também ter um disco e testar a instalação:
DISK=disco.qcow2 sh scripts/test-qemu.sh out/minha-distro-0.1.0-kde-x86_64.iso
```

**VirtualBox:** crie a VM como Linux 64-bit, ative EFI em
Sistema → Placa-mãe, marque "Habilitar VT-x/AMD-V aninhado" se
disponível, vídeo VMSVGA com 128 MB e aceleração 3D.

**Pendrive:** grave com Ventoy, balenaEtcher ou `dd`
(`sudo dd if=minha-distro-*.iso of=/dev/sdX bs=4M status=progress`,
trocando `sdX` pelo seu pendrive — confira duas vezes, o `dd` apaga
o disco de destino). Dê boot pelo pendrive (menu de boot da BIOS/UEFI,
geralmente F12, F8 ou Esc).

## 3. O que esperar no boot

1. **Menu de boot** (syslinux/GRUB) — pressione Enter ou aguarde.
2. **Instalação dos pacotes na RAM** — linhas `Installing ...` por
   1–3 minutos num PC normal. É normal; é o modo live do Alpine.
3. **Serviços subindo** — linhas com `[ ok ]`.
4. **Tela preta rápida** (poucos segundos) e então o **desktop Plasma**
   com login automático do usuário `live` (sem senha).

Tempo total esperado: **2–4 minutos** até o desktop numa VM com
virtualização. Num pendrive em PC real, parecido.

## 4. Se demorar ou travar

- **Mais de 5 minutos instalando pacotes:** quase sempre é
  virtualização desligada ou RAM abaixo do mínimo. Desligue a VM,
  confira a tabela acima e tente de novo.
- **Tela preta depois dos `[ ok ]`:** espere 1 minuto (o desktop é o
  último a carregar). Se continuar preta, aumente a memória de vídeo
  da VM e confirme que a aceleração 3D está ligada.
- **Erro `No space left on device`:** RAM curta para o live. Suba
  para 8 GB (na lite, 6 GB já resolve).
- **Teclado errado:** o padrão é ABNT2. Se o seu for outro layout,
  troque em Configurações → Dispositivos de entrada → Teclado.

## 5. Instalar no disco (opcional)

Já no desktop, abra o **Konsole** e rode:

```sh
setup-alpine
```

Responda às perguntas (teclado `br`, hostname, rede, disco). Atenção:
a instalação **apaga o disco escolhido**. Numa VM, use o disco
virtual criado para o teste.

## 6. O que me mandar de volta

Para eu corrigir rápido o que aparecer, me conte:

- Testou em VM (qual programa?) ou pendrive? Quanta RAM/núcleos deu?
- O desktop abriu? Quanto tempo levou até aparecer?
- Teclado ABNT2 e rede (Wi-Fi/cabo) funcionaram?
- Se travou: uma **foto da tela** e em que etapa parou.

Com isso eu gero a próxima build já com as correções.
