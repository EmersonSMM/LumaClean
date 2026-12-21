#!/bin/bash
# Benchmark de Recursos en Reposo para LumaClean
# Mide el uso de CPU % y memoria residente (RSS) de LumaClean cada 2 segundos

PID=$(pgrep -x "LumaClean" | head -n 1)

if [ -z "$PID" ]; then
    echo "⚠️ LumaClean no está en ejecución. Lánzala con 'open LumaClean.app' antes de medir."
    exit 1
fi

echo "=================================================="
echo "   Benchmark de Consumo en Reposo: LumaClean     "
echo "   PID: $PID                                      "
echo "   Objetivo: CPU < 1.0% | Memoria < 100 MB        "
echo "=================================================="
echo "Presiona Ctrl+C para finalizar la medición."
echo ""
printf "%-10s | %-12s | %-12s | %-10s\n" "Segundo" "CPU (%)" "Memoria (RSS)" "Estado"
echo "--------------------------------------------------"

COUNT=0
TOTAL_CPU=0
TOTAL_RSS=0

while true; do
    STATS=$(ps -p "$PID" -o %cpu,rss | tail -n 1)
    CPU=$(echo "$STATS" | awk '{print $1}')
    RSS_KB=$(echo "$STATS" | awk '{print $2}')
    
    if [ -z "$CPU" ] || [ -z "$RSS_KB" ]; then
        echo "LumaClean finalizó."
        break
    fi
    
    RSS_MB=$(echo "scale=2; $RSS_KB / 1024" | bc)
    
    COUNT=$((COUNT + 1))
    
    STATUS="✅ ÓPTIMO"
    CPU_INT=$(echo "$CPU" | cut -d. -f1)
    if [ "$CPU_INT" -ge 2 ]; then
        STATUS="⚠️ ELEVADO"
    fi
    
    printf "%-10s | %-12s | %-10s MB | %-10s\n" "${COUNT}s" "${CPU}%" "${RSS_MB}" "$STATUS"
    sleep 2
done
