# NEXUS

NEXUS e um conjunto de scripts PowerShell usado para automacao tecnica da MaxData. Ele roda em clientes/servidores Windows e centraliza tarefas de instalacao, atualizacao, transferencia via cloud/WebDAV e utilitarios de suporte.

O projeto e executado normalmente pelo GitHub Pages:

```powershell
irm https://caio-csar.github.io/NEXUS/NEXUS_CORE.ps1 | iex
```

O `NEXUS_CORE.ps1` pede usuario e senha do cloud, valida as credenciais e baixa os modulos sob demanda a partir do repositorio.

## Menu Atual

Menu principal:

```text
[1] Instalar Sistema
[2] Atualizar Sistema
[3] Baixar Ultima Versao
[4] Baixar Pastas Atualizadas
[5] Transferencia Cloud
[6] Utilitarios
[0] Sair
```

Observacao importante: pressionar `ENTER` vazio no menu principal atualiza/recarrega o NEXUS silenciosamente. Essa opcao nao aparece no menu.

Menu de Utilitarios:

```text
[1] Corrigir WMI
[2] Instalar/Verificar ODBC
[3] Abrir Portas
[4] Abrir Pasta do Sistema
[5] Criar Banco Auxiliar
[6] Atualizar Cadeia ICP-Brasil
[7] Criar usuarios no banco
[8] Inserir DLLs faltantes
[0] Voltar
```

## Arquivos Principais

### `NEXUS_CORE.ps1`

Entrada principal do projeto.

Responsabilidades:

- exigir execucao como administrador;
- pedir credenciais do cloud;
- validar acesso WebDAV;
- baixar `NEXUS_SHARED.ps1` uma vez por sessao;
- baixar e executar modulos;
- exibir menu principal;
- recarregar o core quando o usuario pressiona `ENTER` vazio.

### `NEXUS_SHARED.ps1`

Biblioteca comum usada pelos modulos.

Responsabilidades:

- interface basica de console;
- selecao de arquivos e pastas;
- credenciais e Basic Auth;
- chamadas WebDAV;
- listagem de series e versoes;
- download e upload;
- upload chunked para arquivos grandes;
- painel de transferencia para upload/download;
- controle de tempo de execucao apos confirmacao.

Funcoes importantes:

```text
Nova-CredencialNexus
New-NexusBasicAuthHeader
Get-NexusCloudItems
Get-NexusCloudItemsComTipo
Criar-PastaWebDav
Download-NexusArquivo
Upload-NexusArquivo
Upload-NexusArquivoChunked
Mostrar-PainelTransferenciaNexus
Get-NexusSeries
Get-NexusVersoes
Invoke-NexusDownloadVersao
```

### `modulo_instalador.ps1`

Fluxo de instalacao de Terminal ou Servidor.

Hoje ele:

- permite escolher Terminal ou Servidor;
- escolhe pasta principal, normalmente `C:\MAX`;
- lista series e versoes no cloud;
- baixa versao e pastas fiscais;
- instala/valida ODBC;
- pode baixar ISO do SQL Server 2022 no modo Servidor;
- extrai arquivos usando 7-Zip.

### `modulo_upload.ps1`

Transferencia Cloud.

Usa a pasta WebDAV:

```text
/nexus_upload
```

Permite:

- enviar arquivo;
- compactar pasta em ZIP e enviar;
- listar arquivos enviados;
- baixar arquivos da pasta `nexus_upload`.

Arquivos grandes usam upload em partes pelo endpoint Nextcloud:

```text
/remote.php/dav/uploads/<usuario>/<uploadId>
```

O tamanho padrao de chunk e `10 MB`, e o modo chunked entra a partir de `50 MB`.

### `modulo_utilitarios.ps1`

Utilitarios atuais:

- Corrigir WMI;
- Instalar/Verificar ODBC;
- Abrir Portas (Firewall SQL TCP/UDP 1433-1434);
- Abrir Pasta do Sistema.
- Criar Banco Auxiliar;
- Atualizar Cadeia ICP-Brasil (download oficial ITI, SHA-512, instalacao de ACs validas e relatorio local).
- Criar usuarios no banco (detectar SQL local, criar/verificar login, roles e usuario sem duplicar).

O MaxHub nao aparece mais no menu Utilitarios; o codigo de abertura permanece disponivel internamente, sem acionamento pela opcao 3.

### `modulo_backup.ps1`

Modulo antigo de backup. Hoje nao esta no menu principal, mas contem uma logica util para listar bancos locais via `sqlcmd`.

Essa logica ainda deve ser centralizada no `NEXUS_SHARED.ps1` futuramente.

### Abrir Portas

A opcao `[3] Abrir Portas` reaproveita as portas e os nomes das regras
definidos no instalador NEXUS: **1433-1434 TCP/UDP**, com regras de entrada e
saida no Firewall do Windows.

- Solicita confirmacao antes de modificar o Firewall.
- Cria somente regras ausentes; as ja existentes e ativas nao sao duplicadas.
- Se encontrar regras homonimas desativadas ou divergentes, avisa sobre a
  configuracao e nao as substitui silenciosamente.
- Exibe a quantidade de regras criadas, existentes e eventuais falhas.

A abertura de portas deve ser feita apenas em maquinas autorizadas. Requer
privilegios administrativos e nao garante, isoladamente, conectividade SQL;
o servico, instancia, protocolo e demais filtros de rede tambem precisam estar corretos.

### Atualizar Cadeia ICP-Brasil

A opcao `[6]` de Utilitarios executa `Scripts_Uteis/Instalar-ICP-Brasil.ps1`, equivalente ao atualizador entregue no ZIP. Ela solicita confirmacao, baixa a cadeia vigente e o hash SHA-512 do ITI, verifica integridade, importa ACs validas e gera log e CSV.

**Relatorios:** `C:\ProgramData\ICP-Brasil-Atualizador\Execucao-AAAA...`

**Atencao:** a instalacao modifica lojas de confianca da maquina (`LocalMachine\Root` e `LocalMachine\CA`). Utilize apenas em ambientes autorizados. O script nao remove certificados, nao altera certificados pessoais A1/A3 e nao garante que a consulta a SEFAZ ou certificados revogados sejam corrigidos.

### Criar usuarios no banco

A opcao `[7] Criar usuarios no banco` baixa e executa
`Scripts_Uteis/Configurar-LoginMaxdata.ps1` automaticamente.

- Detecta todas as instancias SQL Server **locais em execucao** pelos servicos
  `MSSQLSERVER` (conecta via `localhost`) e `MSSQL$NOME` (via `localhost\NOME`).
- Acessa com autenticacao Windows. Requer permissao `sysadmin` no SQL Server.
- Seleciona o banco do `C:\MAX\max.ini` quando correspondente; se houver so
  um banco de usuario na instancia, usa esse; se houver varios, pede a selecao.
- Em cada instancia, cria o login `maxdata` quando nao existe, verifica as oito
  roles solicitadas e cria o usuario `maxdata` no banco escolhido, com
  `DEFAULT_SCHEMA=dbo`.
- Apenas quando o login esta ausente pede uma nova senha uma unica vez
  (sem publicar senha fixa no repositorio publico).
- Se o usuario `maxdata` ja existir com SID diferente do login, verifica se
  se trata de um **usuario orfao**. Se nao houver outro login ativo associado
  ao SID antigo, nem outro usuario usando o SID do login de destino, solicita
  confirmacao antes de executar `ALTER USER [maxdata] WITH LOGIN = [maxdata]`.
- Nao modifica usuarios contidos, de tipo divergente ou vinculados a outros
  logins ativos. Confere o SID depois da criacao ou do remapeamento.
- Exibe uma linha por instancia: `CONCLUIDO`, `JA EXISTIA` ou `FALHA`.
  Nao redefine senhas, nao remove usuarios e nao modifica outros bancos.

**Importante:** a rotina da permissao `sysadmin` concede controle integral da
instancia. Use somente com autorizacao. Nao modifica todos os bancos
indiscriminadamente.


### Inserir DLLs faltantes

A opcao `[8] Inserir DLLs faltantes` utiliza o mesmo arquivo
`DLLS.rar` baixado pelo `modulo_instalador.ps1`.

- Sempre solicita a selecao da pasta do sistema, mesmo que `C:\MAX` exista. Cancelar nao insere nenhuma DLL.
- Baixa o pacote para uma pasta temporaria, valida sua assinatura RAR e o extrai com 7-Zip
  sem tocar diretamente nos arquivos do sistema.
- Analisa apenas arquivos `.dll` do pacote, preservando os caminhos relativos.
- Copia somente as DLLs ausentes, sem sobrescrever nenhuma DLL ja instalada
  (copia sem overwrite, inclusive para evitar condicoes de corrida).
- Exibe somente o resumo: `X DLLs faltantes foram inseridas.` ou
  `A pasta do sistema ja possui todas as DLLs.`; erros geram mensagem de falha.
- Remove os arquivos temporarios apos a operacao.

A ferramenta nao substitui DLLs existentes, nao registra bibliotecas e nao altera os
outros arquivos contidos no pacote.

## Cloud e WebDAV

O NEXUS usa dois formatos principais.

Navegacao geral:

```text
https://cloud.maxdata.com.br/remote.php/webdav
```

Exemplos:

```text
/VERSOES
/VERSOES/<serie>
/VERSOES/<serie>/<versao>
```

Pasta do usuario:

```text
https://cloud.maxdata.com.br/remote.php/dav/files/<usuario>
```

Exemplos:

```text
/nexus_upload
/REGISTRO_SERVIDORES
```

## ODBC

O projeto usa instaladores versionados no repositorio:

```text
installers/odbc/sqlnclix64.msi
installers/odbc/msodbcsqlx64.msi
```

O objetivo e instalar/validar:

```text
SQL Server Native Client
ODBC Driver 17 for SQL Server
```

O menu Utilitarios tambem tem uma opcao para testar/instalar essas dependencias.

## Registro de Servidor

Existe logica dormente em `modulo_utilitarios.ps1` para registrar informacoes do servidor no cloud.

Ela coleta:

- nome do computador;
- usuario Windows;
- IP local;
- pasta MAX;
- banco lido do `max.ini`;
- empresa consultada no banco;
- versao do Manager;
- Windows;
- PowerShell.

Destino planejado:

```text
/REGISTRO_SERVIDORES
```

Essa funcao saiu do menu por enquanto, mas deve ser reaproveitada futuramente para instalacao de terminais.

## MaxHub

A rotina legada `Abrir-MaxHubNexus` permanece fora do menu Utilitarios. Quando utilizada diretamente por codigo, ela:

1. monta o link confirmado do Google Drive;
2. baixa `MaxHub.rar`;
3. valida assinatura RAR;
4. usa 7-Zip para extrair;
5. localiza o executavel extraido;
6. abre o MaxHub;
7. espera o processo fechar;
8. apaga a pasta temporaria.

## Testes

Os testes ficam em:

```text
tests/
```

Para executar todos:

```powershell
$ErrorActionPreference = 'Stop'
Get-ChildItem -LiteralPath .\tests -Filter *.ps1 | Sort-Object Name | ForEach-Object {
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File $_.FullName
    if ($LASTEXITCODE -ne 0) { throw "Teste falhou: $($_.Name)" }
}
```

Testes atuais:

```text
NEXUS_CACHE_DOWNLOAD_TESTS.ps1
NEXUS_CORE_MENU_TESTS.ps1
NEXUS_DOWNLOAD_PROGRESS_TESTS.ps1
NEXUS_ODBC_INSTALL_TESTS.ps1
NEXUS_REGISTRO_SERVIDOR_TESTS.ps1
NEXUS_TEMPO_CONFIRMacao_TESTS.ps1
NEXUS_UPLOAD_GRANDE_TESTS.ps1
NEXUS_UTILITARIOS_MENU_TESTS.ps1
NEXUS_WMI_RESET_TESTS.ps1
```

## Publicacao

O usuario executa o NEXUS pelo GitHub Pages, mas os modulos sao baixados do GitHub raw.

Depois de alterar arquivos importantes, publique no repositorio `caio-csar/NEXUS` e force rebuild do Pages quando necessario.

Arquivos que normalmente precisam ser publicados juntos:

```text
NEXUS_CORE.ps1
NEXUS_SHARED.ps1
modulo_*.ps1
Scripts_Uteis/*
tests/*
```

## Cuidados

- Nao remover mudancas locais sem autorizacao.
- Evitar alterar arquivos de backup antigos sem necessidade.
- Manter a opcao de `ENTER` vazio como atualizacao silenciosa.
- Evitar expor senha do cloud em texto puro.
- Nao transformar funcoes dormentes em menu sem confirmar o fluxo com o usuario.
- Para arquivos grandes, manter painel de transferencia enxuto para nao prejudicar desempenho.

## Documentos Relacionados

- `docs/ROADMAP.md`: memoria de decisoes e proximos passos.
- `MAXHUB_CONTEXTO_NEXUS.md`: contexto do NEXUS para uso futuro pelo MaxHub.
