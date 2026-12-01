# Carris Motorista — aplicativo Flutter

## Visão geral

Aplicativo móvel para motoristas, desenvolvido em Flutter. O app consome a API do sistema de gestão de motoristas e oferece formações, quizzes, feedback, desafios, recompensas e notificações. A configuração de ambiente é aplicada no momento do build, de modo que o mesmo código pode ser compilado para diferentes servidores sem alteração de fonte.

## Principais funcionalidades

- Login, validação de sessão, logout e registo de dispositivo para notificações.
- Cursos e formações: listagem, detalhe, inscrição, progresso e quiz.
- Feedback e desafios com perguntas e respostas.
- Recompensas, pontos, moedas e histórico de trocas.
- Notificações e preferências de comunicação.
- Onboarding, perfil, mensagens e páginas de apoio.
- Deep links do aplicativo para rotas internas.
- Integração opcional com Firebase para notificações push.

## Stack tecnológico

| Camada | Tecnologia |
|---|---|
| Framework | Flutter 3 com Dart 3 |
| HTTP | Pacote `http` |
| Estado e navegação | Serviços próprios e navegação nativa do Flutter |
| Armazenamento local | Preferências e armazenamento local do dispositivo |
| Push | Firebase Cloud Messaging (opcional) |
| Plataformas | Android, iOS, Web, Linux, macOS e Windows |

## Arquitetura

O código segue uma organização por domínio em `lib/`. As chamadas HTTP ficam em `lib/api/`, com uma classe central de constantes que recebe o endereço base da API em tempo de build. Serviços transversais (sessão, dispositivo, links, notificações) ficam em `lib/services/` e as telas em `lib/pages/`, `lib/courses/`, `lib/interactions/`, `lib/points/`, entre outras.

## Estrutura de diretórios

```text
android/        Projeto Android
ios/            Projeto iOS
web/ linux/ macos/ windows/  Plataformas adicionais
lib/api/        Cliente HTTP, serviços e constantes da API
lib/courses/    Cursos e formações
lib/interactions/ Desafios, quiz e feedback
lib/login/      Autenticação e recuperação de acesso
lib/pages/      Telas principais do aplicativo
lib/points/     Pontos, moedas e recompensas
lib/services/   Serviços de sessão, dispositivo, links e push
lib/theme/      Tema e estilos
lib/widgets/    Componentes reutilizáveis
assets/         Imagens, animações e dados de exemplo
pubspec.yaml    Dependências e configuração do Flutter
```

## Requisitos

- Flutter 3.0 ou superior com Dart 3.
- Android Studio ou Xcode para compilar para Android/iOS.
- Conta Firebase apenas se as notificações push forem usadas.

## Configuração de build

A URL da API é definida no momento do build e não está no código-fonte. As variáveis aceitas são:

| Variável | Obrigatória | Descrição |
|---|---|---|
| `API_BASE_URL` | Sim | Endereço base da API que o aplicativo deve consumir. |
| `DEBUG_TOOLS` | Não | Ativa recursos de depuração e páginas de teste. |

Exemplo de compilação (substitua o valor entre parênteses pelo endereço do ambiente):

```bash
flutter build apk --release --dart-define=API_BASE_URL=(endereco-da-api)
```

Também é possível usar um arquivo local de variáveis de build, não versionado, com o parâmetro correspondente do Flutter.

Sem `API_BASE_URL`, o aplicativo falha de forma explícita na inicialização, em vez de apontar para um endereço errado.

## Execução local

1. Executar a instalação das dependências do Flutter.
2. Compilar ou executar informando `API_BASE_URL` para o ambiente local.
3. Para notificações push, colocar localmente os arquivos de configuração do Firebase (eles não são versionados).

## Build e distribuição

- O build de release deve informar `API_BASE_URL`.
- A assinatura Android (keystore e arquivo de propriedades) não é versionada; deve ser configurada no ambiente de build.
- Os arquivos reais de configuração do Firebase não são versionados.

## Observações

- O repositório contém apenas o código-fonte do aplicativo e os assets do produto.
- Dados de exemplo fictícios podem existir em `assets/data/` para demonstração da interface.
- Não há credenciais, chaves ou endereços de infraestrutura no repositório.

## Licença

Código proprietário. Todos os direitos reservados ao titular do projeto.
