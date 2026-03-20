<# : Script Híbrido BAT/PowerShell para TecNito
@echo off
title TecNito PcScanner - Analizando Hardware...
color 0B
echo =======================================================
echo         TecNito PcScanner - Extrayendo Datos...
echo =======================================================
echo.
echo Por favor espere, recopilando informacion profunda del sistema...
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
         $data["ram_slots"] = "¡Hay $slotsLibres slot(s) libre(s)!"
    } else {
         $data["ram_slots"] = "Sin slots libres"
    }
}

# 6. Almacenamiento
$disks = Get-PhysicalDisk
$diskList = @()
foreach ($disk in $disks) {
    $sizeGB = [math]::Round($disk.Size / 1GB, 2)
    $type = $disk.MediaType
    $bus = $disk.BusType
    $diskList += "$($disk.Model) ($sizeGB GB, $type $bus)"
}
if ($diskList.Count -eq 0) {
    # Fallback si Get-PhysicalDisk falla por permisos
    $disksWMI = Get-CimInstance Win32_DiskDrive
    foreach ($d in $disksWMI) {
        $sizeGB = [math]::Round($d.Size / 1GB, 2)
        $diskList += "$($d.Model) ($sizeGB GB)"
    }
}
$data["storage"] = $diskList -join " | "

# 7. Gráficos
$gpus = Get-CimInstance Win32_VideoController
$gpuList = @()
foreach ($gpu in $gpus) {
    $vramGB = [math]::Round($gpu.AdapterRAM / 1GB, 2)
    $gpuList += "$($gpu.Name) ($vramGB GB VRAM)"
}
$data["gpu_model"] = $gpuList -join " | "
$data["gpu_temp"] = "N/D (Requiere sensor ext.)"

# Construir URL
$baseUrl = "https://nicosgandurra.github.io/PCScanner-TecNito/"
$queryString = "?script=1"

foreach ($key in $data.Keys) {
    $queryString += "&" + $key + "=" + (Get-UrlEncoded $data[$key])
}

$finalUrl = $baseUrl + $queryString

# Abrir en el navegador predeterminado
Start-Process $finalUrl

