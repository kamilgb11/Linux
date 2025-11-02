cat > ~/toolkit1.sh <<'EOF'
#!/usr/bin/env bash

# === KOLORY (jasne/jaskrawe) ===
BRED='\e[1;91m'; BGREEN='\e[1;92m'; BYELLOW='\e[1;93m'
BBLUE='\e[1;94m'; BMAGENTA='\e[1;95m'; BCYAN='\e[1;96m'
BWHITE='\e[1;97m'; RESET='\e[0m'

# === ANIMACJE ===
type_text(){ local s="$1" d="${2:-0.001}"; local i; for ((i=0;i<${#s};i++)); do printf "%s" "${s:$i:1}"; sleep "$d"; done; printf "\n"; }
spinner(){ local p='|/-\' i=0 t="${1:-2}"; local end=$((SECONDS+t)); while [ $SECONDS -lt $end ]; do printf "\r${BYELLOW}[%c]${RESET}" "${p:i++%${#p}:1}"; sleep 0.1; done; printf "\r    \r"; }

# === BANER (czysty ASCII, stabilny w PowerShell/monospace) ===
banner_anim(){
  clear
  echo -e "${BCYAN}"
type_text "⠀⠀⠀⠀⠀⠀⠀⢀⣤⣤⡀"
type_text "⠀⠀⠀⠀⠀⠀⠀⢸⣿⣿⡇"
type_text "⠀⠀⠀⠀⠀⣀⣤⣾⣿⣟"
type_text "⠀⠀⠀⠀⣾⣿⡿⠿⠿⠿⣿⣦"
type_text "⠀⠀⠀⢸⣿⣿⡇⢠⡄⢀⣿⣿⡄"
type_text "⠀⠀⠀⣿⡟⣿⣿⣿⠃⣸⣿⣿⣧"
type_text "⠀⠀⢸⣿⠁⣸⣿⡟⠀⣿⣿⡌⢿⣧"
type_text "⠀⠀⣾⡇⠀⣿⣿⣃⣸⣿⣿⣿⠈⠻⣷⣄⡀"
type_text "⠀⢠⡟⠀⢠⣿⣿⣿⣿⣿⣿⣿⣧⠀⠈⢿⡦"
type_text "⠀⠀⠀⠀⣾⣿⣿⣿⠛⠛⣿⣿⣿⣧"
type_text "⠀⠀⠀⢸⣿⡿⠋⠁⠀⠀⠀⠈⠻⣿⣿⡄"
type_text "⠀⠀⣰⣿⠟⠁⠀⠀⠀⠀⠀⠀⠀⠀⠘⣿⣧"
type_text "⠀⣼⣿⡏⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢹⣿⣧"
type_text "⣸⡿⠋⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠙⢿⣇"
  echo -e "${RESET}"
  echo -e "${BMAGENTA}================= ${BYELLOW}TOOLKIT v1.4 — Kamilowy ${BMAGENTA}=================${RESET}\n"
  spinner 1
}

# === ŚCIEŻKI PLIKÓW ===
PJSIP_FILE="/etc/hae/config/asterisk/pjsip.conf"
EXTENSIONS_FILE="/etc/hae/config/asterisk/extensions.conf"
CONFIG_YML_FILE="/etc/hae/config/controller/config.yml"
BACKUP_DIR="/home/husar/archives"

need_sudo_cp(){ [ -w "$(dirname "$1")" ] && echo "cp" || echo "sudo cp"; }

ensure_context_sets(){
  if ! grep -q '^\[sets\]' "$EXTENSIONS_FILE" 2>/dev/null; then
    echo -e "${BYELLOW}Dodaję kontekst [sets] do ${EXTENSIONS_FILE}${RESET}"
    printf "\n[sets]\n" | sudo tee -a "$EXTENSIONS_FILE" >/dev/null
  fi
}

reload_asterisk(){
  echo -e "${BBLUE}Przeładowuję dialplan...${RESET}"
  if command -v docker >/dev/null 2>&1 && docker ps --format '{{.Names}}' | grep -q '^asterisk$'; then
    docker exec asterisk asterisk -rx "dialplan reload" >/dev/null 2>&1 && echo -e "${BGREEN}OK (docker)${RESET}" || echo -e "${BRED}BŁĄD (docker)${RESET}"
  else
    sudo asterisk -rx "dialplan reload" >/dev/null 2>&1 && echo -e "${BGREEN}OK${RESET}" || echo -e "${BRED}BŁĄD${RESET}"
  fi
}

# === OPCJA 1: BACKUP ===
opcja_backup(){
  echo -e "${BBLUE}Rozpoczynam backup...${RESET}\n"
  mkdir -p "$BACKUP_DIR"
  TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")
  DEST_DIR="$BACKUP_DIR/backup_$TIMESTAMP"
  mkdir -p "$DEST_DIR"

  files=( "$PJSIP_FILE" "$EXTENSIONS_FILE" "$CONFIG_YML_FILE" "/etc/pulse/system.pa" )
  for f in "${files[@]}"; do
    if [ -f "$f" ]; then
      $(need_sudo_cp "$DEST_DIR") "$f" "$DEST_DIR"/
      echo -e "${BGREEN}Skopiowano:${RESET} $f"
    else
      echo -e "${BYELLOW}Pominięto (brak pliku):${RESET} $f"
    fi
  done

  echo -e "${BGREEN}\nBackup wykonany:${RESET} $DEST_DIR\n"

  read -r -p "Wysłać backup na laptop (scp)? [t/N]: " send
  if [[ "$send" =~ ^([tT]|[tT]ak)$ ]]; then
    read -r -p "IP laptopa: " LAPTOP_IP
    LAPTOP_IP=$(echo "$LAPTOP_IP" | tr -d '[:space:]')
    read -r -p "Ścieżka docelowa (Windows), np. C:/Users/TwojUser/Documents/Backupy: " DEST_PATH
    scp -r "$DEST_DIR" "$USER@$LAPTOP_IP":"$DEST_PATH" && \
      echo -e "${BGREEN}Wysłano na ${LAPTOP_IP}:${DEST_PATH}${RESET}" || \
      echo -e "${BRED}Nie udało się wysłać.${RESET}"
  fi
}

# === OPCJA 2: GENERATOR UŻYTKOWNIKA SIP (PJSIP + extensions) ===
opcja_generator_sip(){
  echo -e "${BCYAN}Dodawanie użytkownika SIP (PJSIP)${RESET}\n"
  read -r -p "Nazwa użytkownika (np. hae_Torun): " NAZWA
  read -r -p "Hasło: " HASLO
  read -r -p "Numer SIP (np. 9995): " NUMER

  sudo tee -a "$PJSIP_FILE" >/dev/null <<EOP
[$NAZWA]
type=endpoint
transport=transport-udp
context=sets
disallow=all
allow=ulaw,g722,opus
auth=$NAZWA
aors=$NAZWA

[$NAZWA]
type=auth
auth_type=userpass
password=$HASLO
username=$NAZWA

[$NAZWA]
type=aor
max_contacts=10
EOP

  ensure_context_sets
  sudo tee -a "$EXTENSIONS_FILE" >/dev/null <<EOD
exten => $NUMER,1,Dial(PJSIP/$NAZWA,10,A(dong))
  same => n,Hangup()
EOD

  echo -e "${BGREEN}Dodano $NAZWA / $NUMER.${RESET}"
  reload_asterisk
}

# === OPCJA 2a: SZYBKIE DZWONIENIE DO WIELU (Page) — poprawiona składnia ===
opcja_page_multi(){
  echo -e "${BCYAN}Konfiguracja dzwonienia do wielu stacji (Page)${RESET}\n"
  read -r -p "Numer grupy (np. 8888): " GRP
  read -r -p "Lista endpointów (np. hae_Mielec hae_Wojslaw hae_Test3): " LISTA
  read -r -p "Nazwa dźwięku gongu (domyślnie: dong) — ENTER by zostawić: " GONG
  GONG="${GONG:-dong}"

  # rozbij po spacji/ przecinku / &
  IFS=' ,&' read -r -a ARR <<< "$LISTA"
  TARGETS=""
  for ep in "${ARR[@]}"; do
    [ -z "$ep" ] && continue
    if [[ "$ep" == PJSIP/* ]]; then
      t="$ep"
    else
      t="PJSIP/$ep"
    fi
    if [ -z "$TARGETS" ]; then TARGETS="$t"; else TARGETS="$TARGETS&$t"; fi
  done

  if [ -z "$TARGETS" ]; then
    echo -e "${BRED}Nie podano żadnego endpointu.${RESET}"
    return
  fi

  ensure_context_sets
  sudo tee -a "$EXTENSIONS_FILE" >/dev/null <<EOPAGE
exten => $GRP,1,Page($TARGETS,A($GONG))
  same => n,Hangup()
EOPAGE

  echo -e "${BGREEN}Dodano Page dla ${BWHITE}$GRP${RESET}: ${BYELLOW}Page($TARGETS,A($GONG))${RESET}"
  reload_asterisk
}

# === OPCJA 3: TEST AUDIO ===
opcja_test_audio(){
  echo -e "${BBLUE}Odtwarzanie testowego dźwięku...${RESET}\n"
  echo -e "${BWHITE}1) 1.wav${RESET}"
  echo -e "${BWHITE}2) test.wav${RESET}"
  read -r -p "Wybór [1-2]: " W
  case "$W" in
    1) sudo paplay audio/1.wav ;;
    2) sudo paplay audio/test.wav ;;
    *) echo -e "${BRED}Nieprawidłowy wybór.${RESET}" ;;
  esac
}

# === MENU ===
while true; do
  banner_anim
  echo -e "${BGREEN}1)${RESET} ${BWHITE}Backup konfiguracji${RESET}"
  echo -e "${BGREEN}2)${RESET} ${BWHITE}Generator SIP (PJSIP + extensions)${RESET}"
  echo -e "${BGREEN}2a)${RESET} ${BWHITE}Dzwonienie do wielu (Page)${RESET}"
  echo -e "${BGREEN}3)${RESET} ${BWHITE}Test audio (paplay)${RESET}"
  echo -e "${BRED}4) Wyjście${RESET}\n"
  read -r -p "Wybierz opcję: " WYBOR

  case "$WYBOR" in
    1) opcja_backup ;;
    2) opcja_generator_sip ;;
    2a|2A) opcja_page_multi ;;
    3) opcja_test_audio ;;
    4) echo -e "${BRED}Zamykanie...${RESET}"; exit 0 ;;
    *) echo -e "${BRED}Nieprawidłowy wybór.${RESET}"; sleep 1 ;;
  esac
done
EOF

chmod +x ~/toolkit1.sh
echo "Zainstalowano ~/toolkit1.sh"
