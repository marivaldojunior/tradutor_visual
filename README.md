# Tradutor visual em tempo real

App 2 do plano de estudos de Flutter com visão computacional e IA. O usuário aponta a câmera para um cardápio ou uma placa, e o app desenha a tradução em cima do texto original. O ponto principal de estudo é a conversão de coordenadas entre a imagem analisada e a tela.

**Fase atual:** Fase 2 — Coordenadas: as caixas do OCR ficam alinhadas em retrato, paisagem e paisagem invertida, com a câmera traseira ou a frontal (espelhada), em FILL_CENTER ou FIT_CENTER. A conta fica toda no Dart (ADR 0002). No flavor dev, um modo de depuração desenha a grade, os cantos da imagem e os números da câmera.

**Próximo passo:** Fase 3 — Tradução: identificação de idioma, tradução e texto traduzido no lugar do original.

Módulos do `scanner-vc-ia-rfid` estudados neste app: `vision-ocr-*`, `ai-language`.

## Arquitetura

```
tradutor_visual/
├── app/                                 # Flutter: UI, estado (Riverpod), adaptadores
├── packages/
│   ├── tradutor_visual_core/         # Dart puro: domínio, regras, interfaces, fakes
│   └── tradutor_visual_native/       # Plugin Android: Kotlin + ponte Pigeon
│       └── pigeons/plataforma_api.dart  # Contrato da ponte (fonte do código gerado)
├── docs/adr/                            # Decisões técnicas
└── pubspec.yaml                         # Pub workspace + scripts do Melos
```

| Dart (Flutter) | Kotlin (plugin) |
| --- | --- |
| Overlay com `CustomPainter` | Preview e análise com CameraX |
| Conversão de coordenadas (imagem → tela) | ML Kit OCR: latino, chinês, japonês, coreano |
| Estabilização do texto entre frames | ML Kit Language ID |
| Cache de traduções | ML Kit Translation (on-device) |
| Tela de gestão dos modelos de idioma | Download dos modelos, com progresso por `EventChannel` |

## Requisitos

- Flutter 3.50 (Dart 3.14) ou mais novo.
- JDK 17 ou mais novo.
- Um aparelho Android físico.

## Como rodar

1. Instale as dependências na raiz do monorepo:

   ```powershell
   flutter pub get
   ```

2. Conecte o aparelho Android com a depuração USB ligada.

3. Rode o app no flavor dev:

   ```powershell
   cd app; flutter run --flavor dev
   ```

## Comandos

| Comando | O que faz |
| --- | --- |
| `dart run melos run analyze` | Análise estática em todos os pacotes. |
| `dart run melos run test` | Todos os testes. |
| `dart run melos run pigeon` | Gera de novo o código da ponte depois de mudar `pigeons/plataforma_api.dart`. |
| `flutter run --flavor prod --release` | Roda o flavor prod (rode dentro de `app/`). |

## Flavors

| Flavor | Nome no aparelho | Diferenças |
| --- | --- | --- |
| `dev` | Tradutor DEV | Faixa "DEV" e ferramentas de depuração. Flavor padrão. |
| `prod` | Tradutor visual | Sem ferramentas de depuração. |

O release ainda assina com a chave de debug. Configure uma chave de release antes de publicar.

## Roadmap

- [x] **Fase 0 — Estrutura:** monorepo, flavors, CI e ponte mínima com o Kotlin.
- [x] **Fase 1 — OCR ao vivo:** blocos de texto do OCR latino desenhados como retângulos sobre o preview.
- [x] **Fase 2 — Coordenadas:** rotação, escala e crop corretos em retrato, paisagem e câmera frontal.
- [ ] **Fase 3 — Tradução:** identificação de idioma, tradução e texto traduzido no lugar do original.
- [ ] **Fase 4 — Multi-script:** escolha automática do reconhecedor (latino ou CJK) pelo idioma detectado.
- [ ] **Fase 5 — Modelos:** tela para baixar e apagar modelos, com regra de Wi-Fi e espaço em disco.
