<# : Script Híbrido BAT/PowerShell para TecNito
@echo off
title TecNito PcScanner - Analizando Hardware...
color 0B
echo =======================================================
echo         TecNito PcScanner - Extrayendo Datos...
echo =======================================================
echo.
echo TIP: Si ejecutas este archivo como Administrador,
echo la lectura de temperaturas sera mucho mas precisa.
echo.
echo Por favor espere, recopilando informacion profunda...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Invoke-Expression $([System.IO.File]::ReadAllText('%~f0'))"
echo.
echo Abriendo navegador...
timeout /t 3 >nul
exit /b
#>

# --- INICIO DEL SCRIPT POWERSHELL ---
$ErrorActionPreference = "SilentlyContinue"

Function Get-UrlEncoded {
    param([string]$str)
    if ([string]::IsNullOrEmpty($str)) { return "" }
    return [uri]::EscapeDataString($str.Trim())
}

$data = @{}

# 1. Sistema
$os = Get-CimInstance Win32_OperatingSystem
$data["os_name"] = $os.Caption
$data["os_arch"] = $os.OSArchitecture

$battery = Get-CimInstance Win32_Battery
if ($battery) {
    $data["battery"] = "Presente ($($battery.EstimatedChargeRemaining)%)"
} else {
    $data["battery"] = "No detectada (PC de Escritorio)"
}

# 2. Computadora (Notebook/Desktop)
$cs = Get-CimInstance Win32_ComputerSystem
$data["nb_brand"] = $cs.Manufacturer
$data["nb_model"] = $cs.Model

# 3. Procesador
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$data["cpu_name"] = $cpu.Name
$data["cpu_cores"] = $cpu.NumberOfCores
$data["cpu_threads"] = $cpu.NumberOfLogicalProcessors

# 4. Placa Base
$mb = Get-CimInstance Win32_BaseBoard
$data["mb_brand"] = $mb.Manufacturer
$data["mb_model"] = $mb.Product
$data["mb_sn"] = $mb.SerialNumber

$bios = Get-CimInstance Win32_BIOS
$data["mb_bios"] = $bios.SMBIOSBIOSVersion

# 5. Memoria RAM
$rams = Get-CimInstance Win32_PhysicalMemory
$ramTotal = 0
$ramModules = @()
foreach ($ram in $rams) {
    $capGB = [math]::Round($ram.Capacity / 1GB, 2)
    $ramTotal += $capGB
    $ramModules += "$($capGB)GB $($ram.Speed)MHz"
}
$data["ram_total"] = "$ramTotal GB"
$data["ram_desc"] = $ramModules -join " + "

$memArray = Get-CimInstance Win32_PhysicalMemoryArray
if ($memArray) {
    $slotsLibres = $memArray.MemoryDevices - $rams.Count
    if ($slotsLibres -gt 0) {
         $data["ram_slots"] = "Hay $slotsLibres slot(s) libre(s)"
    } else {
         $data["ram_slots"] = "Sin slots libres"
    }
}

# 6. Almacenamiento Fisico
$disks = Get-PhysicalDisk
$diskList = @()
foreach ($disk in $disks) {
    $sizeGB = [math]::Round($disk.Size / 1GB, 2)
    $type = $disk.MediaType
    $bus = $disk.BusType
    $diskList += "$($disk.Model) ($sizeGB GB, $type $bus)"
}
if ($diskList.Count -eq 0) {
    $disksWMI = Get-CimInstance Win32_DiskDrive
    foreach ($d in $disksWMI) {
        $sizeGB = [math]::Round($d.Size / 1GB, 2)
        $diskList += "$($d.Model) ($sizeGB GB)"
    }
}
$data["storage"] = $diskList -join " | "

# 6.5 Particiones y Llenado (NUEVO)
$partitions = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3"
$partList = @()
foreach ($part in $partitions) {
    if ($part.Size -gt 0) {
        $sizeGB = [math]::Round($part.Size / 1GB, 1)
        $freeGB = [math]::Round($part.FreeSpace / 1GB, 1)
        $usedGB = $sizeGB - $freeGB
        $pctUsed = [math]::Round(($usedGB / $sizeGB) * 100, 0)
        
        # Alerta visual rapida para el tecnico si tiene menos de 10% libre
        $alerta = ""
        if ($pctUsed -gt 90) { $alerta = " ⚠️ CRITICO" }
        
        $partList += "$($part.DeviceID) ($pctUsed% lleno, libres $freeGB GB de $sizeGB GB)$alerta"
    }
}
$data["partitions"] = $partList -join " | "

# 7. Gráficos
$gpus = Get-CimInstance Win32_VideoController
$gpuList = @()
foreach ($gpu in $gpus) {
    $vramGB = [math]::Round($gpu.AdapterRAM / 1GB, 2)
    $gpuList += "$($gpu.Name) ($vramGB GB VRAM)"
}
$data["gpu_model"] = $gpuList -join " | "

# 8. Temperaturas WMI y NVIDIA (NUEVO)
$cpuTempStr = "N/D (Intenta ejecutar como Admin)"
$gpuTempStr = "N/D"

# A) Intentar leer temperatura de GPU si es NVIDIA
try {
    $nvTemp = & "nvidia-smi" --query-gpu=temperature.gpu --format=csv,noheader 2>$null
    if ($nvTemp -match "\d+") {
        $gpuTempStr = "$nvTemp °C (Sensor Nvidia)"
    }
} catch {}

# B) Intentar leer ACPI Thermal Zones (Generalmente sirve para CPU/Motherboard)
try {
    $thermals = Get-CimInstance -Namespace "root\wmi" -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue
    if ($thermals) {
        $validTemps = @()
        foreach ($t in $thermals) {
            # WMI devuelve la temperatura en decimas de grados Kelvin. Validamos que no sean valores residuales.
            if ($t.CurrentTemperature -gt 2000 -and $t.CurrentTemperature -lt 4000) {
                $celsius = [math]::Round(($t.CurrentTemperature / 10) - 273.15, 1)
                # Filtramos lecturas falsas comunes (como las clavadas en 0, 27.8 o 100 constantes)
                if ($celsius -gt 10 -and $celsius -lt 110) {
                    $validTemps += "$celsius °C"
                }
            }
        }
        if ($validTemps.Count -gt 0) {
            $cpuTempStr = $validTemps -join ", "
        } else {
            $cpuTempStr = "Sensor bloqueado por BIOS"
        }
    }
} catch {}

$data["cpu_temp"] = $cpuTempStr
$data["gpu_temp"] = $gpuTempStr

# Construir URL
$baseUrl = "https://nicosgandurra.github.io/PCScanner-TecNito/"
$queryString = "?script=1"

foreach ($key in $data.Keys) {
    $queryString += "&" + $key + "=" + (Get-UrlEncoded $data[$key])
}

$finalUrl = $baseUrl + $queryString

# Abrir en el navegador predeterminado
Start-Process $finalUrl