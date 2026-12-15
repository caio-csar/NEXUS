$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$scriptFile = Join-Path $repo 'Scripts_Uteis/Configurar-LoginMaxdata.ps1'
$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($scriptFile, [ref]$tokens, [ref]$errors)
if ($errors.Count -gt 0) { throw "Sintaxe invalida: $($errors | Out-String)" }

$matches = @($ast.FindAll({
    param($node)
    $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and
        $node.Name -eq 'Ensure-UsuarioMaxdataNexusSql'
}, $true))
if ($matches.Count -ne 1) { throw 'Funcao de remapeamento maxdata nao encontrada.' }
. ([scriptblock]::Create($matches[0].Extent.Text))

function Invoke-NexusSql {
    param(
        [System.Data.SqlClient.SqlConnection]$Conexao,
        [string]$Sql,
        [hashtable]$Parametros = @{},
        [switch]$Scalar
    )
    if ($Sql.Contains('name = N''maxdata'' AND sid = SUSER_SID(N''maxdata'')')) {
        return [int]$script:mapeado
    }
    if ($Sql.Contains('SELECT COUNT(1) FROM sys.database_principals WHERE name = N''maxdata''')) {
        return [int]$script:usuarioExiste
    }
    if ($Sql.Contains('name <> N''maxdata'' AND sid = SUSER_SID(N''maxdata'')')) {
        return [int]$script:outroUsuario
    }
    if ($Sql.Contains('type_desc + N''|'' + authentication_type_desc')) {
        return $script:tipo
    }
    if ($Sql.Contains('JOIN sys.server_principals AS sp ON dp.sid = sp.sid')) {
        return $script:loginAnterior
    }
    if ($Sql.Contains('ALTER USER [maxdata] WITH LOGIN = [maxdata]')) {
        $script:alteracoes++
        if (-not $script:falhaVerificacao) { $script:mapeado = $true }
        return
    }
    if ($Sql.Contains('CREATE USER [maxdata] FOR LOGIN [maxdata]')) {
        $script:criacao++
        $script:usuarioExiste = $true
        $script:mapeado = $true
        return
    }
    throw "SQL inesperado no teste: $Sql"
}

function Read-Host { param([string]$Prompt) return $script:resposta }
function Nova-Cenario {
    $script:usuarioExiste = $true
    $script:mapeado = $false
    $script:outroUsuario = $false
    $script:tipo = 'SQL_USER|INSTANCE'
    $script:loginAnterior = $null
    $script:resposta = 'S'
    $script:alteracoes = 0
    $script:criacao = 0
    $script:falhaVerificacao = $false
}
function Teste-Falha {
    param([System.Data.SqlClient.SqlConnection]$Conexao, [string]$Parte)
    $erro = $null
    try { [void](Ensure-UsuarioMaxdataNexusSql -Conexao $Conexao) }
    catch { $erro = $_.Exception.Message }
    if (-not $erro -or $erro -notlike "*$Parte*") {
        throw "Erro esperado '$Parte' nao encontrado. Recebido: $erro"
    }
}

$con = New-Object System.Data.SqlClient.SqlConnection
try {
    Nova-Cenario
    $script:mapeado = $true
    if ((Ensure-UsuarioMaxdataNexusSql -Conexao $con) -ne 'JA_EXISTIA') {
        throw 'Usuario ja correto deveria ser reconhecido sem mudanca.'
    }
    if ($script:alteracoes -ne 0) { throw 'Nao alterar usuario ja mapeado.' }

    Nova-Cenario
    $script:usuarioExiste = $false
    if ((Ensure-UsuarioMaxdataNexusSql -Conexao $con) -ne 'CRIADO' -or $script:criacao -ne 1) {
        throw 'Usuario ausente deveria ser criado.'
    }

    Nova-Cenario
    if ((Ensure-UsuarioMaxdataNexusSql -Conexao $con) -ne 'REMAPEADO' -or $script:alteracoes -ne 1) {
        throw 'Usuario orfao sem conflitos deveria ser remapeado apos confirmacao.'
    }

    Nova-Cenario
    $script:loginAnterior = 'outro_login'
    Teste-Falha -Conexao $con -Parte 'login ativo'
    if ($script:alteracoes -ne 0) { throw 'Nao remapear SID vinculado a outro login.' }

    Nova-Cenario
    $script:outroUsuario = $true
    Teste-Falha -Conexao $con -Parte 'outro usuario'
    if ($script:alteracoes -ne 0) { throw 'Nao remapear login ja usado por outro usuario.' }

    Nova-Cenario
    $script:tipo = 'SQL_USER|DATABASE'
    Teste-Falha -Conexao $con -Parte 'nao pode ser remapeado'
    if ($script:alteracoes -ne 0) { throw 'Nao remapear usuario contido.' }

    Nova-Cenario
    $script:resposta = 'N'
    Teste-Falha -Conexao $con -Parte 'cancelado'
    if ($script:alteracoes -ne 0) { throw 'Nao remapear sem confirmacao.' }

    Nova-Cenario
    $script:falhaVerificacao = $true
    Teste-Falha -Conexao $con -Parte 'nao foi confirmado'
    if ($script:alteracoes -ne 1) { throw 'Teste nao exerceu a verificacao pos-remapeamento.' }

    Write-Host 'NEXUS_LOGIN_MAXDATA_ORFAO_TESTS OK' -ForegroundColor Green
}
finally { $con.Dispose() }
