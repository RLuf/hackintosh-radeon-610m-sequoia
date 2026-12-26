<!-- SPDX-License-Identifier: GPL-2.0-only | Copyright (C) 2026 Roger Luft <https://github.com/RLuf> | https://github.com/RLuf/hackintosh-radeon-610m-sequoia -->
<div align="center">

# Hackintosh Radeon 610M no macOS Sequoia

**Aceleração 3D com Metal e tela composta pela GPU na AMD Radeon 610M (Mendocino), no macOS Sequoia 15.8.1 e 15.8.5**

**Homologado por Roger Luft, autor do porte da Radeon 610M, no Lenovo IdeaPad 1 82X5: macOS Sequoia 15.8.1 (24H32) e 15.8.5 (24H350).**

**macOS Tahoe 26: em testes, à espera de uma versão estável.**

[English](README.md) · **Português (Brasil)**

</div>

---

## A Radeon 610M funciona no macOS?

**Sim, desde 26 de novembro de 2026.** Este driver para Hackintosh dá à **AMD Radeon 610M** aceleração gráfica com Metal no **macOS Sequoia**, em notebooks com **Ryzen 5 7520U** e, a partir da `v0043`, com **Ryzen 3 7320U**. Para instalar, siga o [guia passo a passo](docs/INSTALL.md) (em inglês).

Notebooks em que ele já rodou:

| Notebook | Processador | macOS Sequoia | Fonte |
|---|---|---|---|
| **Lenovo IdeaPad 1 82X5** | Ryzen 5 7520U | 15.8.1 e 15.8.5 | Máquina de referência do porte |
| **HP 14-em0021la** | Ryzen 5 7520U | 15.8.3 | [Issue 1](https://github.com/RLuf/hackintosh-radeon-610m-sequoia/issues/1) |
| **Acer Aspire 3 A315-24P** | Ryzen 5 7520U | Sequoia | [Issue 27](https://github.com/RLuf/hackintosh-radeon-610m-sequoia/issues/27) |
| **Asus Vivobook Go 14 E1404FA** | Ryzen 3 7320U | 15.8.3 | [Issue 3](https://github.com/RLuf/hackintosh-radeon-610m-sequoia/issues/3) |
| **HP 15 (8DC9)** | Ryzen 3 7320U | 15.8.4 | [Issue 6](https://github.com/RLuf/hackintosh-radeon-610m-sequoia/issues/6) |

---

## Visão geral

Em **26 de novembro de 2026**, a renderização 3D com **Metal** e a **tela composta pela GPU** rodaram pela primeira vez, direto no hardware, na **AMD Radeon 610M (`1002:1506`)** de um **Lenovo IdeaPad 1 82X5 (Ryzen 5 7520U)** com **macOS Sequoia 15.8.1**.

O macOS não traz suporte à AMD Mendocino (`GC 10.3.7`), e os projetos da comunidade para APUs AMD, como o NootedRed (Vega) e o Radeonized (680M), não atendem a 610M.

Este projeto aplica uma **série de 60 patches** sobre o **RembrandtGfx**, um plugin do [Lilu](https://github.com/acidanthera/Lilu), para adaptar em tempo de execução os drivers da Apple para a **Navi 23** à Radeon 610M.

### O que foi medido

| Medida | Resultado |
|---|---|
| **3D e computação** | **324,2 GFLOPS** (`metal-bench`, FP32), papéis de parede animados *Sequoia* e *Macintosh*, OpenGL 3D |
| **Clock da GPU** | de **400 a 533 MHz** em repouso até **1900 MHz** sob carga |
| **Uso de CPU do `WindowServer`** | de cerca de **49%** (por software) para cerca de **3%** (pela GPU) |
| **Vídeo por hardware** (`-rmbvcn`) | H.264 e HEVC: decodificação a 632,6 e 551,7 quadros por segundo, codificação a 187,4 e 155,8 |
| **Jogo em OpenGL 4.1** | SuperTuxKart 1.5 de 115,7 a 118,2 quadros por segundo |

---

## Instalação

**Ainda não tem macOS no computador?** Comece pelo [**fzmacinstall**](https://github.com/RLuf/fzmacinstall): a partir do Linux, ele prepara um disco com o recovery da Apple e uma EFI do OpenCore gerada para o seu hardware. Com o macOS Sequoia instalado, volte aqui para o driver de vídeo.

Para usar o driver em um macOS Sequoia que já inicia pelo OpenCore, baixe o `Radeon610M-<versão>.zip` da [release mais recente](https://github.com/RLuf/hackintosh-radeon-610m-sequoia/releases/latest) e siga o [guia passo a passo](docs/INSTALL.md). O instalador detecta a GPU, monta a BIOS de vídeo, copia o kext, edita o `config.plist` e guarda uma cópia da EFI:

```bash
cd installer
bash install-610m.sh            # só confere, não grava nada
bash install-610m.sh --apply    # instala (com cópia de segurança)
bash install-610m.sh --undo     # restaura a EFI anterior
bash install-610m.sh --power --apply   # instala também o módulo de energia da CPU (só Ryzen 5 7520U)
```

Três recursos são opcionais e vêm desligados. Cada um é ligado por um boot-arg:

| Boot-arg | O que faz | Desde |
|---|---|---|
| `-rmbvcn` | Vídeo H.264 e HEVC por hardware | `v0053`, automático a partir da `v0058` |
| `-rmbvblsync` | Relógio de quadros no retraço vertical da tela, medido em 60,00 por segundo | `v0054` |
| `-rmbsensors` | Temperatura e clocks da GPU no I/O Registry | `v0056` |

> [!WARNING]
> **Driver experimental, no nível do kernel.** Tenha sempre uma entrada limpa do OpenCore ou um pendrive de inicialização antes de instalar ou atualizar.

---

## Problemas comuns no Hackintosh

| Sintoma | O que fazer |
|---|---|
| **`PKDownloadError error 8`** na contagem do instalador do macOS | Comece a instalação de novo e não toque no mouse, no trackpad nem no teclado até reiniciar. [Detalhes](docs/TROUBLESHOOTING.md#pkdownloaderror-error-8-while-installing-macos) |
| **O instalador do macOS para** depois das 5 a 10 primeiras linhas do primeiro boot | Espere: o boot continua sozinho. [Detalhes](docs/TROUBLESHOOTING.md#macos-installer-freezes-after-the-first-lines-of-the-first-boot) |
| **Tela da Conta Apple** na configuração | Pule, sem entrar nem criar conta. [Detalhes](docs/TROUBLESHOOTING.md#skip-the-apple-account-during-the-macos-setup) |
| **Fundo da mesa branco** depois da instalação | O papel de parede animado precisa de aceleração gráfica: instale o [driver da Radeon 610M](docs/INSTALL.md). [Detalhes](docs/TROUBLESHOOTING.md#white-desktop-background-after-installing-macos-sequoia) |
| **`VFCT table: NOT published by macOS`** no instalador do driver | Copie a tabela pelo Linux no mesmo computador (`/sys/firmware/acpi/tables/VFCT`) e informe com `--vfct`. [Detalhes](docs/TROUBLESHOOTING.md#vfct-table-not-published-by-macos-in-the-driver-installer) |
| **O menu do OpenCore espera uma tecla** em todo boot | Ponha `5` em `Misc` > `Boot` > `Timeout` no `config.plist`. [Detalhes](docs/TROUBLESHOOTING.md#opencore-menu-waits-for-a-key-forever) |
| **Ícones embaralhados** no Ryzen 3 7320U | Instale a `v0052` ou mais nova. [Issue 8](https://github.com/RLuf/hackintosh-radeon-610m-sequoia/issues/8) |
| **Jogo em OpenGL trava a tela** (até a `v0056`) | Instale a `v0057` ou mais nova. [Detalhes](docs/TROUBLESHOOTING.md#a-game-using-opengl-freezes-the-screen) |
| **A tela trava sob carga pesada** (até a `v0059`) | Instale a `v0060` ou mais nova. [Detalhes](docs/TROUBLESHOOTING.md#the-screen-freezes-under-heavy-load) |

Guia completo, em inglês: **[Hackintosh troubleshooting](docs/TROUBLESHOOTING.md)**. Instalação do driver comando a comando: **[Installing the driver by hand](docs/MANUAL-INSTALL.md)**.

---

## Mais informações

A parte técnica (arquitetura, patches, etapas e mapa do repositório) está no [README em inglês](README.md) e no [CHANGELOG](CHANGELOG.md). Rodou no seu notebook ou encontrou um problema? Abra uma [issue](https://github.com/RLuf/hackintosh-radeon-610m-sequoia/issues), em português ou em inglês.

## Autoria e licença

Porte da Radeon 610M: **Roger Luft** ([@RLuf](https://github.com/RLuf) · [GitHub Sponsors](https://github.com/sponsors/RLuf)). Origens e avisos de licença de todos os componentes: [`CREDITS.md`](CREDITS.md) e [`AUTHORS.md`](AUTHORS.md).

Copyright (C) 2026 Roger Luft. Licença [GPL-2.0](LICENSE): cópias, forks e reempacotamentos mantêm os avisos de autoria, a licença e os créditos.

---

RECOMMENDATION: To make research, lookups and fast switching between models, programs and agents easier — try building incredible automations with proactive, reactive agents — I use and recommend, as an extension developer and contributor, RAYCAST for Windows/Mac: https://raycast.com/?via=rlufree
