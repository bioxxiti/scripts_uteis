#!/bin/bash

# ==============================================================================
#
# Script de Verificação de Sistema para Debian e Ubuntu
#
# Descrição: Coleta e exibe informações detalhadas sobre hardware, rede,
#            armazenamento, USB, temperatura, saúde do sistema e processos.
# Autor: Gemini (Modificado)
# Versão: 3.0
#
# ==============================================================================

# Cores para a saída
VERDE='\033[0;32m'
AMARELO='\033[1;33m'
AZUL='\033[0;34m'
VERMELHO='\033[0;31m'
NC='\033[0m' # Sem Cor

# --- VERIFICAÇÃO INICIAL DE FERRAMENTAS ---
echo -e "${AZUL}Verificando as ferramentas necessárias...${NC}"

# Lista de pacotes atualizada com as novas necessidades
declare -A PACOTES
PACOTES=( 
    ["lshw"]="lshw" 
    ["sysstat"]="mpstat" 
    ["ethtool"]="ethtool" 
    ["speedtest-cli"]="speedtest-cli" 
    ["fio"]="fio" 
    ["dmidecode"]="dmidecode" 
    ["lsusb"]="usbutils"
    ["smartctl"]="smartmontools"
    ["upower"]="upower"
    ["curl"]="curl"
    ["lpstat"]="cups-client"
    ["iwconfig"]="wireless-tools"
    ["lspci"]="pciutils"
)
PACOTES_FALTANDO=()

for pacote in "${!PACOTES[@]}"; do
    comando=${PACOTES[$pacote]}
    # Tratamento especial para pacotes cujos comandos principais diferem do nome da chave
    if [ "$pacote" == "sysstat" ]; then comando="mpstat"; fi
    if [ "$pacote" == "lsusb" ]; then comando="lsusb"; fi
    if [ "$pacote" == "smartctl" ]; then comando="smartctl"; fi
    if [ "$pacote" == "iwconfig" ]; then comando="iwconfig"; fi
    if [ "$pacote" == "lspci" ]; then comando="lspci"; fi
    if [ "$pacote" == "lpstat" ]; then comando="lpstat"; fi

    if ! command -v $comando &> /dev/null; then
        PACOTES_FALTANDO+=($pacote)
    fi
done

# Se houver pacotes faltando, pergunta ao usuário
if [ ${#PACOTES_FALTANDO[@]} -ne 0 ]; then
    echo -e "${AMARELO}Algumas ferramentas não estão instaladas.${NC}"
    echo "Para um relatório completo, os seguintes pacotes são necessários:"
    for pacote in "${PACOTES_FALTANDO[@]}"; do
        echo " - ${PACOTES[$pacote]} (comando base: $pacote)"
    done
    echo
    read -p "Deseja instalá-los agora? (s/n): " resposta
    if [[ "$resposta" =~ ^[Ss]$ ]]; then
        echo "Instalando pacotes... Por favor, digite sua senha de sudo se solicitado."
        PACOTES_APT=""
        for cmd in "${PACOTES_FALTANDO[@]}"; do
            PACOTES_APT="$PACOTES_APT ${PACOTES[$cmd]}"
        done
        sudo apt update && sudo apt install -y $PACOTES_APT
        echo -e "${VERDE}Instalação concluída. Continuando com o script...${NC}"
        sleep 2
    else
        echo -e "${AMARELO}Instalação pulada. O relatório pode ser incompleto.${NC}"
        sleep 2
    fi
fi
# --- FIM DA VERIFICAÇÃO ---

clear

# Cabeçalho do Relatório
echo -e "${AZUL}======================================================================${NC}"
echo -e "${AZUL}     RELATÓRIO DE VERIFICAÇÃO DO SISTEMA (DEBIAN/UBUNTU)              ${NC}"
echo -e "${AZUL}======================================================================${NC}"
echo

# 1) INFORMAÇÕES GERAIS E SAÚDE DO SISTEMA
echo -e "${VERDE}1) INFORMAÇÕES GERAIS E SAÚDE DO SISTEMA${NC}"
echo "----------------------------------------------------------------------"
echo -e "Data e Hora do Relatório: $(date +"%d/%m/%Y %H:%M:%S")"
echo -e "Hostname do Computador: $(hostname)"
IP_LOCAL=$(hostname -I | awk '{print $1}')
echo -e "IP Local do Computador: ${IP_LOCAL:-Não encontrado}"

# Novas informações: SO, Kernel e Uptime
OS_VERSION=$(grep -w "PRETTY_NAME" /etc/os-release | cut -d '=' -f 2 | tr -d '"')
KERNEL_VERSION=$(uname -r)
UPTIME=$(uptime -p 2>/dev/null || uptime | awk -F'( |,|:)+' '{print $6" "$7", "$8" horas, "$9" minutos"}')

echo -e "Sistema Operacional: ${OS_VERSION:-Desconhecido}"
echo -e "Versão do Kernel: $KERNEL_VERSION"
echo -e "Tempo de Atividade (Uptime): $UPTIME"
echo

echo "--- Hardware do Computador ---"
FABRICANTE=$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo "Desconhecido")
MODELO_PC=$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo "Desconhecido")
PLACA_MAE_FAB=$(cat /sys/class/dmi/id/board_vendor 2>/dev/null || echo "Desconhecido")
PLACA_MAE_MOD=$(cat /sys/class/dmi/id/board_name 2>/dev/null || echo "Desconhecido")

if command -v dmidecode &> /dev/null; then
    NUMERO_SERIE=$(sudo dmidecode -s system-serial-number 2>/dev/null | grep -v '^#')
else
    NUMERO_SERIE=$(sudo cat /sys/class/dmi/id/product_serial 2>/dev/null || echo "Desconhecido/Requer Sudo")
fi

echo "Fabricante: $FABRICANTE"
echo "Modelo do Equipamento: $MODELO_PC"
echo "Número de Série: ${NUMERO_SERIE:-Informação não disponível}"
echo "Placa-Mãe: $PLACA_MAE_FAB (Modelo: $PLACA_MAE_MOD)"
echo "----------------------------------------------------------------------"
echo

# 1.1) BATERIA (Se for notebook)
if command -v upower &> /dev/null; then
    BATERIA=$(upower -e | grep 'battery' | head -n 1)
    if [ -n "$BATERIA" ]; then
        echo -e "${VERDE}1.1) STATUS DA BATERIA${NC}"
        echo "----------------------------------------------------------------------"
        ESTADO=$(upower -i $BATERIA | grep "state" | awk '{print $2}')
        CAPACIDADE=$(upower -i $BATERIA | grep "capacity" | awk '{print $2}')
        PORCENTAGEM=$(upower -i $BATERIA | grep "percentage" | awk '{print $2}')
        echo "Estado Atual: $ESTADO (Na tomada/Descarregando)"
        echo "Carga Atual: $PORCENTAGEM"
        echo "Saúde da Bateria (Capacidade Original vs Atual): $CAPACIDADE"
        echo "----------------------------------------------------------------------"
        echo
    fi
fi

# 2) MEMÓRIA RAM E SWAP
echo -e "${VERDE}2) MEMÓRIA RAM E SWAP${NC}"
echo "----------------------------------------------------------------------"
MEM_TOTAL_GB=$(free -m | awk 'NR==2{printf "%.2f", $2/1024}')
MEM_USO_GB=$(free -m | awk 'NR==2{printf "%.2f", $3/1024}')
SWAP_TOTAL=$(free -m | awk '/^Swap:/ {printf "%.2f", $2/1024}')
SWAP_USO=$(free -m | awk '/^Swap:/ {printf "%.2f", $3/1024}')

echo "Memória RAM Total: $MEM_TOTAL_GB GB"
echo "Memória RAM em Utilização: $MEM_USO_GB GB"
echo "Swap Total (Memória Virtual): $SWAP_TOTAL GB"
echo "Swap em Utilização: $SWAP_USO GB"
if (( $(echo "$SWAP_USO > 0.5" | bc -l) )); then
    echo -e "${AMARELO}Aviso: O sistema está usando Swap ativamente, o que pode causar lentidão.${NC}"
fi
echo "----------------------------------------------------------------------"
echo

# 3) PROCESSADOR E TEMPERATURA
echo -e "${VERDE}3) PROCESSADOR (CPU)${NC}"
echo "----------------------------------------------------------------------"
MARCA_CPU=$(grep "vendor_id" /proc/cpuinfo | uniq | awk -F': ' '{print $2}')
MODELO_CPU=$(grep "model name" /proc/cpuinfo | uniq | awk -F': ' '{print $2}')
NUCLEOS_CPU=$(nproc)
VELOCIDADE_CPU=$(grep "cpu MHz" /proc/cpuinfo | awk -F': ' '{printf "%.2f GHz\n", $2/1000}' | head -n 1)

echo "Marca do Processador: ${MARCA_CPU:-Informação não disponível}"
echo "Modelo do Processador: ${MODELO_CPU:-Informação não disponível}"
echo "Quantidade de Núcleos: $NUCLEOS_CPU"
echo "Velocidade (aproximada): $VELOCIDADE_CPU"

if command -v mpstat &> /dev/null; then
    CPU_USO=$(mpstat 1 1 | awk '/Average:/ {print 100 - $12"%"}')
    echo "Utilização Atual do Processador: $CPU_USO"
else
    echo -e "Utilização Atual do Processador: ${AMARELO}mpstat não instalado.${NC}"
fi

# Temperatura da CPU
echo -n "Temperatura Atual da CPU: "
if [ -f /sys/class/thermal/thermal_zone0/temp ]; then
    TEMP_RAW=$(cat /sys/class/thermal/thermal_zone0/temp)
    TEMP_C=$((TEMP_RAW / 1000))
    echo "${TEMP_C}°C"
else
    echo -e "${AMARELO}Sensor não detectado via sysfs.${NC}"
fi
echo "----------------------------------------------------------------------"
echo

# 4) ARMAZENAMENTO AVANÇADO
echo -e "${VERDE}4) ARMAZENAMENTO (DISCO)${NC}"
echo "----------------------------------------------------------------------"
echo "Discos Físicos Instalados (Modelos):"
lsblk -d -o NAME,MODEL,SIZE,TYPE | awk '$4=="disk" && $1!~"loop" {print "  - /dev/"$1" | Modelo: "$2" | Tamanho: "$3}'
echo

echo "Saúde S.M.A.R.T. dos Discos Físicos:"
if command -v smartctl &> /dev/null; then
    for disk in $(lsblk -d -n -o NAME -e 7,11,252); do
        SAUDE=$(sudo smartctl -H /dev/$disk 2>/dev/null | grep "SMART overall-health" | awk -F: '{print $2}' | xargs)
        if [ -z "$SAUDE" ]; then SAUDE="Não suportado ou requer permissão root"; fi
        echo "  - /dev/$disk: $SAUDE"
    done
else
    echo -e "  ${AMARELO}smartmontools não instalado.${NC}"
fi
echo

echo "Sistemas de Arquivos Somente Leitura (Prevenção de Falhas):"
RO_FS=$(grep -w "ro" /proc/mounts | grep -v -E "squashfs|tmpfs|devtmpfs|sysfs|proc|cgroup|pstore|efivarfs|securityfs|debugfs|mqueue|hugetlbfs|tracefs|bpf")
if [ -z "$RO_FS" ]; then
    echo "  - Nenhuma partição crítica está em modo Somente Leitura (OK)."
else
    echo -e "  - ${VERMELHO}ALERTA: Partições em modo Somente Leitura encontradas (Possível falha de disco):${NC}"
    echo "$RO_FS" | awk '{print "    " $1 " montado em " $2}'
fi
echo

echo "Resumo de Espaço e Partições:"
DF_TOTAL=$(df -h --total -x squashfs -x tmpfs -x devtmpfs -x efivarfs 2>/dev/null | grep -i "total$")

if [ -n "$DF_TOTAL" ]; then
    ESPACO_TOTAL=$(echo "$DF_TOTAL" | awk '{print $2}')
    ESPACO_USADO=$(echo "$DF_TOTAL" | awk '{print $3}')
    ESPACO_LIVRE=$(echo "$DF_TOTAL" | awk '{print $4}')
    echo "  - Espaço Total: $ESPACO_TOTAL"
    echo "  - Espaço Utilizado: $ESPACO_USADO"
    echo "  - Espaço Livre: $ESPACO_LIVRE"
else
    echo "  - Não foi possível calcular o espaço global."
fi

TOTAL_PARTICOES=$(lsblk -lno TYPE 2>/dev/null | grep -w "part" | wc -l)
echo "  - Total de Partições Físicas: $TOTAL_PARTICOES"
echo

echo "Teste de Desempenho do Disco (Leitura/Gravação Sequencial):"
if command -v fio &> /dev/null; then
    TEST_FILE="fio_test_file.tmp"
    trap 'rm -f $TEST_FILE' EXIT

    echo "  Realizando teste... Isso pode levar cerca de 1 minuto."
    WRITE_RESULT=$(fio --name=write_test --ioengine=libaio --iodepth=64 --bs=1M --direct=1 --rw=write --size=512M --runtime=30 --filename=$TEST_FILE --group_reporting | grep -oP 'bw=\K[^,]+')
    READ_RESULT=$(fio --name=read_test --ioengine=libaio --iodepth=64 --bs=1M --direct=1 --rw=read --size=512M --runtime=30 --filename=$TEST_FILE --group_reporting | grep -oP 'bw=\K[^,]+')
    
    echo -e "  - Velocidade de Gravação: ${VERDE}$WRITE_RESULT${NC}"
    echo -e "  - Velocidade de Leitura:  ${VERDE}$READ_RESULT${NC}"

    rm -f $TEST_FILE
else
    echo -e "  ${AMARELO}O pacote 'fio' não está instalado para realizar o teste.${NC}"
fi
echo "----------------------------------------------------------------------"
echo

# 5) CONEXÕES E DISPOSITIVOS USB
echo -e "${VERDE}5) DISPOSITIVOS USB${NC}"
echo "----------------------------------------------------------------------"
if command -v lsusb &> /dev/null; then
    QTD_BARRAMENTOS=$(lsusb | awk '{print $2}' | sort -u | wc -l)
    echo "Barramentos (Controladoras) Detectadas: $QTD_BARRAMENTOS"
    echo
    echo "Dispositivos Conectados:"
    lsusb | grep -v "root hub" | while read -r line; do
        BUS=$(echo $line | awk '{print $2}')
        DEVICE=$(echo $line | awk '{print $4}' | tr -d ':')
        NOME=$(echo $line | cut -d ' ' -f 7-)
        echo "  - Bus $BUS | Dispositivo $DEVICE : $NOME"
    done
    
    if [ $(lsusb | grep -v "root hub" | wc -l) -eq 0 ]; then
        echo "  - Nenhum dispositivo USB externo detectado."
    fi
else
    echo -e "  ${AMARELO}O pacote 'usbutils' (lsusb) não está instalado.${NC}"
fi
echo "----------------------------------------------------------------------"
echo

# 6) REDE E CONECTIVIDADE PROFUNDA
echo -e "${VERDE}6) REDE E CONECTIVIDADE${NC}"
echo "----------------------------------------------------------------------"
INTERFACE_REDE_ATIVA=$(ip route | grep '^default' | awk '{print $5}' | head -n 1)

echo "Placa de Rede Ativa: ${INTERFACE_REDE_ATIVA:-Nenhuma}"
if [ -n "$INTERFACE_REDE_ATIVA" ]; then
    MAC_ADDR=$(cat /sys/class/net/$INTERFACE_REDE_ATIVA/address 2>/dev/null)
    echo "  - Endereço MAC: ${MAC_ADDR:-Desconhecido}"

    if command -v lshw &> /dev/null; then
        sudo lshw -class network -short | grep "$INTERFACE_REDE_ATIVA" | awk '{print "  - Modelo: " $3, $4, $5, $6, $7 " (" $2 ")"}' || echo "  - Não foi possível obter o modelo."
    else
        echo -e "  - Modelo: ${AMARELO}lshw não instalado.${NC}"
    fi

    if command -v ethtool &> /dev/null; then
        VELOCIDADE_REDE=$(sudo ethtool $INTERFACE_REDE_ATIVA 2>/dev/null | grep "Speed:" | awk '{print $2}')
        if [[ "$VELOCIDADE_REDE" == "1000Mb/s" || "$VELOCIDADE_REDE" == "2500Mb/s" || "$VELOCIDADE_REDE" == "10000Mb/s" ]]; then
            echo "  - Transferência: $VELOCIDADE_REDE (Gigabit)"
        elif [[ -n "$VELOCIDADE_REDE" && "$VELOCIDADE_REDE" != "Unknown!" ]]; then
            echo "  - Transferência: $VELOCIDADE_REDE (Megabit)"
        else
            echo "  - Transferência: Velocidade não detectada (Wi-Fi ou Cabo Desconectado)."
        fi
    fi

    # Informações de Wi-Fi
    if command -v iwconfig &> /dev/null && iwconfig $INTERFACE_REDE_ATIVA &>/dev/null; then
        SSID=$(iwgetid $INTERFACE_REDE_ATIVA -r)
        SINAL=$(iwconfig $INTERFACE_REDE_ATIVA | grep -i "Link Quality" | awk '{print $2}' | cut -d '=' -f 2)
        echo "  - Rede Wi-Fi (SSID): ${SSID:-Desconhecido}"
        echo "  - Qualidade do Sinal: ${SINAL:-Desconhecido}"
    fi
fi
echo

echo "Configurações de IP e Roteamento:"
IP_PUB=$(curl -s --connect-timeout 3 ifconfig.me || echo "Indisponível")
DNS_SERVERS=$(grep -i '^nameserver' /etc/resolv.conf | awk '{print $2}' | paste -sd ", ")
GATEWAY_PADRAO=$(ip route | grep '^default' | awk '{print $3}' | head -n 1)

echo "  - IP Público: $IP_PUB"
echo "  - Servidores DNS: ${DNS_SERVERS:-Não encontrados}"
echo "  - Gateway Padrão (Roteador): ${GATEWAY_PADRAO:-Não encontrado}"

if [ -n "$GATEWAY_PADRAO" ]; then
    if ping -c 1 -W 2 $GATEWAY_PADRAO &> /dev/null; then
        echo "  - Ping no Roteador ($GATEWAY_PADRAO): ${VERDE}Sucesso (Rede Local OK)${NC}"
    else
        echo -e "  - Ping no Roteador ($GATEWAY_PADRAO): ${VERMELHO}Falha (Problema na Rede Local/Wi-Fi)${NC}"
    fi
fi
echo

echo "Teste de Conexão com a Internet:"
if ping -c 1 8.8.8.8 &> /dev/null; then
    echo -e "  - Status: ${VERDE}Conectado à Internet.${NC}"
    echo
    echo "Teste de Velocidade de Internet:"
    if command -v speedtest-cli &> /dev/null; then
        echo "  Realizando teste... Isso pode levar um minuto."
        speedtest-cli --simple | awk -F': ' '{printf "  - %s: %s\n", $1, $2}'
    else
        echo -e "  ${AMARELO}speedtest-cli não está instalado para realizar o teste.${NC}"
    fi
else
    echo -e "  - Status: ${VERMELHO}Não foi possível conectar à Internet.${NC}"
fi
echo "----------------------------------------------------------------------"
echo

# 7) MULTIMÍDIA E PERIFÉRICOS
echo -e "${VERDE}7) MULTIMÍDIA E PERIFÉRICOS${NC}"
echo "----------------------------------------------------------------------"
if command -v lspci &> /dev/null; then
    echo "Placa de Vídeo (GPU):"
    lspci -nn | grep -i -E "vga|display" | awk -F': ' '{print "  - " $2}'
    echo
    echo "Dispositivos de Áudio:"
    lspci -nn | grep -i "audio" | awk -F': ' '{print "  - " $2}'
else
    echo -e "${AMARELO}Pacote pciutils (lspci) não instalado.${NC}"
fi
echo

echo "Impressoras Configuradas (CUPS):"
if command -v lpstat &> /dev/null; then
    IMPRESSORAS=$(lpstat -p 2>/dev/null)
    if [ -n "$IMPRESSORAS" ]; then
        echo "$IMPRESSORAS" | awk '{print "  - " $0}'
    else
        echo "  - Nenhuma impressora instalada ou CUPS inativo."
    fi
else
    echo -e "  ${AMARELO}Pacote cups-client (lpstat) não instalado.${NC}"
fi
echo "----------------------------------------------------------------------"
echo

# 8) PROCESSOS E LOGS CRÍTICOS
echo -e "${VERDE}8) PROCESSOS E LOGS CRÍTICOS${NC}"
echo "----------------------------------------------------------------------"
echo "Top 3 Processos Consumindo Mais CPU:"
ps -eo pid,comm,%cpu --sort=-%cpu | head -n 4 | awk 'NR>1 {print "  - PID: "$1" | Processo: "$2" | Uso: "$3"%"}'
echo

echo "Top 3 Processos Consumindo Mais RAM:"
ps -eo pid,comm,%mem --sort=-%mem | head -n 4 | awk 'NR>1 {print "  - PID: "$1" | Processo: "$2" | Uso: "$3"%"}'
echo

echo "Serviços do Sistema com Falha (systemd):"
SERVICOS_FALHOS=$(systemctl --failed --no-pager --plain | grep "failed")
if [ -n "$SERVICOS_FALHOS" ]; then
    echo -e "${VERMELHO}$SERVICOS_FALHOS${NC}" | awk '{print "  - " $1 " (" $2 ")"}'
else
    echo "  - Nenhum serviço essencial falhou ao iniciar."
fi
echo

echo "Últimos Erros Críticos do Sistema (Kernel/Hardware):"
if command -v dmesg &> /dev/null; then
    ERROS_KERNEL=$(sudo dmesg -T --level=err,crit,alert,emerg 2>/dev/null | tail -n 5)
    if [ -n "$ERROS_KERNEL" ]; then
        echo "$ERROS_KERNEL" | awk '{print "  - " $0}'
    else
        echo "  - Nenhum erro crítico recente encontrado no log do Kernel."
    fi
else
    echo "  - Comando dmesg não disponível para leitura."
fi
echo "----------------------------------------------------------------------"
echo
echo -e "${AZUL}======================================================================${NC}"
echo -e "${AZUL}                          FIM DO RELATÓRIO                            ${NC}"
echo -e "${AZUL}======================================================================${NC}"
