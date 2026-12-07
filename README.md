# Conserto do Logitech G27 no Windows 11

Um único arquivo, `CONSERTAR-G27.bat`, que faz o volante **Logitech G27** voltar a ser reconhecido no Windows 11 no modo completo: 900°, embreagem e câmbio.

## Como usar

1. Baixe o [`CONSERTAR-G27.bat`](CONSERTAR-G27.bat). No GitHub, use **Raw** e depois **Salvar como**.
2. Dê **dois cliques** no arquivo e responda **Sim** quando o Windows pedir permissão de administrador.
   - Se aparecer "O Windows protegeu o computador", clique em **Mais informações → Executar assim mesmo**. Isso acontece com qualquer `.bat` baixado da internet.
3. Desconecte o USB do volante quando ele pedir e aperte ENTER. O PC **reinicia sozinho**.
4. Depois do reinício, a etapa 2 abre sozinha. Ela baixa o Logitech Gaming Software 5.10.127 e abre o instalador: clique em Avançar até terminar.
5. Ligue a fonte do volante e plugue o USB numa porta **traseira** do PC, sem hub. O script avisa se funcionou.

Se algo der errado, rode o arquivo de novo: ele continua de onde parou.

## O que ele faz

| Problema | Correção |
|---|---|
| **Integridade de Memória** (HVCI) bloqueia o driver antigo do G27 | Desliga pelo registro (`DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity`) |
| Restos de drivers Logitech antigos (`LGBusEnum`, `LGJoyXICore`, `LGVirHid`...) | Remove os pacotes com `pnputil` e limpa dispositivos fantasma |
| G HUB ou versão errada do LGS (volante aparece como *Driving Force*, só 200°) | Fecha o G HUB e pede pra desinstalar o LGS que não seja 5.10.x |
| Windows suspendendo o USB | Desliga a suspensão seletiva de USB no plano de energia |
| Driver certo | Baixa o LGS 5.10.127 **do servidor oficial da Logitech** e confere o **SHA-256** antes de instalar |

O teste final olha o ID do aparelho: `VID_046D&PID_C29B` = modo nativo completo; `PID_C294` = modo básico ou de compatibilidade.

## ⚠️ Avisos

- **Desligar a Integridade de Memória reduz a segurança do PC.** Para religar: Segurança do Windows → Segurança do dispositivo → Isolamento de núcleo.
- Mouse e teclado Logitech que usam o G HUB continuam funcionando. Feche o G HUB antes de jogar com o G27.
- O script cria a pasta `C:\ProgramData\G27Fix` e uma tarefa agendada temporária (`G27Fix-Etapa2`), que se apaga sozinha na etapa 2.
- ✅ **Testado e funcionando** num PC real com Windows 11 e G27 (dez/2026). Se funcionou ou deu problema com você, conta numa [issue](../../issues): ajuda a cobrir outras configurações.

## Como funciona por dentro

O `.bat` é um *polyglot*: as primeiras linhas pedem permissão de administrador e chamam o PowerShell, que lê o próprio arquivo e executa tudo que vem depois do marcador `#__PS__#`. Assim é um arquivo só e dá pra ler o código inteiro antes de rodar.

Licença MIT.
