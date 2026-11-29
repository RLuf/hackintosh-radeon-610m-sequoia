#!/bin/bash
# Confere, depois do reinício, se o driver da Radeon 610M subiu. Só lê; não muda nada.
#   bash confere-610m.sh
set -u
OK=0; FALHA=0
ok() { printf '   ok     %s\n' "$*"; OK=$((OK + 1)); }
falha() { printf '   FALHA  %s\n' "$*"; FALHA=$((FALHA + 1)); }

echo "== Radeon 610M: conferência depois do boot"
ARGS=$(sysctl -n kern.bootargs)
case " $ARGS " in
  *" rmbstage=3 "*) ok "boot-args com rmbstage=3" ;;
  *) falha "boot-args sem rmbstage=3 ($ARGS): o boot não veio pela EFI com o driver" ;;
esac
if kmutil showloaded --list-only 2>/dev/null | grep -q RembrandtGfx; then ok "RembrandtGfx carregado"
else falha "RembrandtGfx não está carregado"; fi
if kmutil showloaded --list-only 2>/dev/null | grep -q 'as.vit9696.Lilu'; then ok "Lilu carregado"
else falha "Lilu não está carregado"; fi
if ioreg -c IOAccelerator 2>/dev/null | grep -q IOAccelerator; then ok "acelerador da GPU presente (ioreg -c IOAccelerator)"
else falha "ioreg -c IOAccelerator vazio: sem aceleração"; fi
MET=$(system_profiler SPDisplaysDataType 2>/dev/null | sed -n 's/^ *Metal Support: *//p' | head -1)
if [ -n "$MET" ]; then ok "Metal: $MET"; else falha "o macOS não informa suporte a Metal"; fi
LOG=/private/var/log/rmb-msgbuf.log
if [ -r "$LOG" ]; then
  P=$(grep -o 'kext patch [0-9a-z]*' "$LOG" | tail -1)
  [ -n "$P" ] && ok "log do driver: $P"
fi
echo
if [ $FALHA -eq 0 ]; then echo "Tudo certo: $OK conferências passaram."
else echo "$FALHA conferência(s) falharam. Abra uma issue com a saída acima e o arquivo $LOG (se existir)."; exit 1; fi
