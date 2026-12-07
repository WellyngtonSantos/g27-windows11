@echo off
title Conserto G27 - Windows 11
net session >nul 2>&1 || (powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs" & exit /b)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$f='%~f0'; $a='%~1'; iex (((Get-Content -LiteralPath $f -Raw) -split ('#__'+'PS__#'))[1])"
exit /b
#__PS__#
# =====================================================================
#  CONSERTO DO LOGITECH G27 NO WINDOWS 11
#  E so dar DOIS CLIQUES neste arquivo. Ele faz tudo sozinho:
#   Etapa 1: limpa drivers antigos, desliga a Integridade de Memoria,
#            ajusta o USB e reinicia o PC.
#   Etapa 2: (abre sozinha apos reiniciar) baixa o Logitech Gaming
#            Software 5.10.127 do site oficial, confere o arquivo,
#            instala e testa se o volante foi reconhecido.
#  Pode rodar de novo quantas vezes quiser: ele continua de onde parou.
# =====================================================================
$ProgressPreference = 'SilentlyContinue'
$DIR  = "$env:ProgramData\G27Fix"
$MARK = "$DIR\etapa1.ok"
$TASK = 'G27Fix-Etapa2'
$URL  = 'https://download01.logi.com/web/ftp/pub/techsupport/joystick/lgs510_x64.exe'
$SHA  = 'E07A278EAB65DF9FA50B3C454627C7169BEB41824015839D2A0368CAF284CA76'
$PAGE = 'https://support.logi.com/hc/en-us/articles/360024699674--Downloads-G27-Racing-Wheel'
$HVCI = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'
$DRV  = 'lgjoy|lgbusenum|lgvirhid|lgsfilt|logi_joy|lgjoyhid'

function Say($t, $c = 'White') { Write-Host $t -ForegroundColor $c }
function Fim { Say ''; Read-Host 'Aperte ENTER para fechar' | Out-Null; exit }

function Get-LGS {
    Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
                     'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -match 'Logitech Gaming Software' }
}
function LGS-Certo { [bool](Get-LGS | Where-Object { $_.DisplayVersion -like '5.10*' }) }
function HVCI-Ligada {
    try { (Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction Stop).SecurityServicesRunning -contains 2 }
    catch { $false }
}
function Desligar-HVCI {
    if (-not (Test-Path $HVCI)) { New-Item -Path $HVCI -Force | Out-Null }
    Set-ItemProperty -Path $HVCI -Name Enabled -Value 0 -Type DWord
}

# ---------------- ETAPA 1 ----------------
function Etapa1 {
    Say '=== ETAPA 1 de 2: preparando o Windows ===' Cyan
    Say 'No final o PC vai REINICIAR sozinho. Salve o que estiver aberto.' Yellow
    Say 'DESCONECTE o cabo USB do volante agora.' Yellow
    Read-Host 'Depois aperte ENTER' | Out-Null

    $outro = Get-LGS | Where-Object { $_.DisplayVersion -notlike '5.10*' }
    if ($outro) {
        Say "Encontrei outra versao do Logitech Gaming Software ($(@($outro.DisplayVersion) -join ', '))." Yellow
        Say 'Vou abrir a lista de programas: desinstale o "Logitech Gaming Software".' Yellow
        Start-Process appwiz.cpl
        Read-Host 'Quando terminar de desinstalar, aperte ENTER' | Out-Null
    }

    Get-Process lghub* -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

    Say 'Removendo drivers antigos de volante...'
    Get-WindowsDriver -Online -ErrorAction SilentlyContinue |
        Where-Object { $_.ProviderName -match 'Logitech' -and $_.OriginalFileName -match $DRV } |
        ForEach-Object { pnputil /delete-driver $_.Driver /uninstall /force *> $null; Say "  removido $($_.Driver)" DarkGray }
    Get-PnpDevice -ErrorAction SilentlyContinue |
        Where-Object { $_.InstanceId -match 'VID_046D' -and $_.Status -eq 'Unknown' } |
        ForEach-Object { pnputil /remove-device "$($_.InstanceId)" *> $null }

    Say 'Desligando a Integridade de Memoria (ela bloqueia o driver do G27)...'
    Desligar-HVCI

    Say 'Impedindo o Windows de desligar o USB do volante...'
    $sub = '2a737441-1930-4402-8d77-b2bebba308a3'; $set = '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'
    powercfg /setacvalueindex SCHEME_CURRENT $sub $set 0 *> $null
    powercfg /setdcvalueindex SCHEME_CURRENT $sub $set 0 *> $null
    powercfg /setactive SCHEME_CURRENT *> $null

    # Agenda a etapa 2 para abrir sozinha depois do reinicio
    New-Item -Path $DIR -ItemType Directory -Force | Out-Null
    $bat = "$DIR\CONSERTAR-G27.bat"
    if ($f -ne $bat) { Copy-Item -LiteralPath $f -Destination $bat -Force }
    Set-Content -Path $MARK -Value 'ok'
    $user = "$env:USERDOMAIN\$env:USERNAME"
    $act = New-ScheduledTaskAction -Execute 'cmd.exe' -Argument "/c `"$bat`" etapa2"
    $trg = New-ScheduledTaskTrigger -AtLogOn -User $user
    $prn = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Highest
    Register-ScheduledTask -TaskName $TASK -Action $act -Trigger $trg -Principal $prn -Force | Out-Null

    Say ''
    Say 'Etapa 1 concluida. O PC vai reiniciar em 15 segundos.' Green
    Say 'Depois de entrar no Windows, a etapa 2 abre sozinha.' Green
    shutdown /r /t 15
    Start-Sleep 5
    exit
}

# ---------------- ETAPA 2 ----------------
function Etapa2 {
    Unregister-ScheduledTask -TaskName $TASK -Confirm:$false -ErrorAction SilentlyContinue
    Say '=== ETAPA 2 de 2: instalando o software do volante ===' Cyan

    if (HVCI-Ligada) {
        Say 'A Integridade de Memoria ainda esta ligada. Desliguei de novo.' Red
        Say 'Reinicie o PC e de dois cliques neste arquivo outra vez.' Red
        Desligar-HVCI; Fim
    }

    if (-not (LGS-Certo)) {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        New-Item -Path $DIR -ItemType Directory -Force | Out-Null
        $exe = "$DIR\lgs510_x64.exe"
        Say 'Baixando o Logitech Gaming Software 5.10.127 do site oficial da Logitech...'
        $ok = $false
        for ($i = 1; $i -le 6 -and -not $ok; $i++) {
            try { Invoke-WebRequest -Uri $URL -OutFile $exe -UseBasicParsing; $ok = $true }
            catch { Say "  aguardando internet ($i/6)..." DarkGray; Start-Sleep 10 }
        }
        if (-not $ok -or (Get-FileHash $exe -Algorithm SHA256).Hash -ne $SHA) {
            Say 'Nao consegui baixar o arquivo certo. Vou abrir a pagina oficial da Logitech.' Red
            Say 'Baixe o "Logitech Gaming Software 5.10.127" 64 bits, instale e depois rode este arquivo de novo.' Red
            Start-Process $PAGE; Fim
        }
        Say 'Arquivo conferido (original da Logitech).' Green
        Say 'Vai abrir o instalador: clique em Avancar/Next ate terminar.' Yellow
        Say 'Se ele perguntar sobre reiniciar, escolha reiniciar DEPOIS.' Yellow
        Start-Process -FilePath $exe -Wait
        Remove-Item $exe -Force -ErrorAction SilentlyContinue
    }
    Verificar
}

# ---------------- TESTE FINAL ----------------
function Verificar {
    Say ''
    Say '>> Ligue a fonte do volante na tomada e plugue o USB numa porta TRASEIRA do PC (sem hub ou extensor).' Yellow
    Say 'Esperando o volante aparecer (ate 3 minutos)...'
    $estado = 'nada'
    for ($i = 0; $i -lt 60; $i++) {
        $d = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -match 'VID_046D&PID_(C29B|C294)' }
        if ($d | Where-Object { $_.InstanceId -match 'PID_C29B' }) { $estado = 'ok'; break }
        if ($d) { $estado = 'basico' }
        Start-Sleep 3
    }
    Say ''
    switch ($estado) {
        'ok' {
            Say 'FUNCIONOU! O G27 foi reconhecido no modo completo (900 graus, embreagem e cambio).' Green
            Say 'Espere o volante girar de um lado pro outro (calibracao).'
            Say 'No Logitech Gaming Software, clique no volante e coloque Graus de rotacao = 900.'
            Remove-Item $MARK -Force -ErrorAction SilentlyContinue
            Start-Process joy.cpl
        }
        'basico' {
            Say 'O volante apareceu, mas em modo basico (o driver da Logitech ainda nao carregou).' Yellow
            Say 'Reinicie o PC e de dois cliques neste arquivo de novo, com o volante conectado.' Yellow
        }
        default {
            Say 'O volante nao apareceu.' Red
            Say 'Confira se a fonte esta ligada, troque de porta USB e rode este arquivo de novo.' Red
        }
    }
    Fim
}

# ---------------- DECIDE O QUE FAZER ----------------
if (LGS-Certo) {
    if (HVCI-Ligada) {
        Desligar-HVCI
        Say 'Desliguei a Integridade de Memoria. O PC vai reiniciar em 15 segundos.' Yellow
        Say 'Depois de reiniciar, de dois cliques neste arquivo de novo.' Yellow
        shutdown /r /t 15; Start-Sleep 5; exit
    }
    Verificar
}
elseif ($a -eq 'etapa2' -or ((Test-Path $MARK) -and -not (HVCI-Ligada))) { Etapa2 }
else { Etapa1 }